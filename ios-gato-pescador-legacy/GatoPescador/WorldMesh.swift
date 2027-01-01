// LEGACY_DISABLED: original 3D/modern implementation kept for reference. Not compiled in iOS 9 legacy target.
#if false
import Foundation
import CoreLocation
import simd

struct MeshData: Sendable {
    var pos: [SIMD3<Float>] = []
    var nor: [SIMD3<Float>] = []
    var idx: [Int32] = []
    var isEmpty: Bool { idx.isEmpty }
    mutating func tri(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ c: SIMD3<Float>, _ n: SIMD3<Float>) {
        let base = Int32(pos.count)
        pos.append(contentsOf: [a, b, c]); nor.append(contentsOf: [n, n, n])
        idx.append(contentsOf: [base, base + 1, base + 2])
    }
    mutating func quad(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ c: SIMD3<Float>, _ d: SIMD3<Float>, _ n: SIMD3<Float>) {
        tri(a, b, c, n); tri(a, c, d, n)
    }
}

struct WorldMeshes: Sendable {
    var roads = MeshData(), walls = MeshData(), roofs = MeshData(), parks = MeshData(), water = MeshData()
    var sand = MeshData(), shallow = MeshData(), foam = MeshData(), trunks = MeshData(), leaves = MeshData(), shadows = MeshData()
}

// MARK: - Vector tiles (OpenFreeMap / OpenMapTiles)

struct TileFeature: Sendable {
    var layer: String
    var type: Int            // 1 point, 2 line, 3 polygon
    var tags: [String: String]
    var rings: [[SIMD2<Float>]]   // em metros locais (x leste, y norte)
}

enum MVT {
    struct Reader {
        let d: [UInt8]; var i = 0
        init(_ d: [UInt8]) { self.d = d }
        var atEnd: Bool { i >= d.count }
        mutating func varint() -> UInt64 {
            var r: UInt64 = 0, s: UInt64 = 0
            while i < d.count { let c = d[i]; i += 1; r |= UInt64(c & 0x7f) << s; if c < 0x80 { break }; s += 7; if s > 63 { break } }
            return r
        }
        mutating func bytes() -> ArraySlice<UInt8> {
            let l = Int(varint()); let e = min(d.count, i + l); let r = d[i..<e]; i = e; return r
        }
        mutating func skip(_ wt: UInt64) {
            switch wt { case 0: _ = varint(); case 1: i += 8; case 2: _ = bytes(); case 5: i += 4; default: i = d.count }
        }
    }

    static func value(_ b: ArraySlice<UInt8>) -> String {
        var r = Reader(Array(b)); var out = ""
        while !r.atEnd {
            let k = r.varint(); let f = k >> 3, wt = k & 7
            switch (f, wt) {
            case (1, 2): out = String(decoding: r.bytes(), as: UTF8.self)
            case (2, 5): var v: UInt32 = 0; for j in 0..<4 { v |= UInt32(r.d[r.i + j]) << (8 * UInt32(j)) }; r.i += 4; out = String(Float(bitPattern: v))
            case (3, 1): var v: UInt64 = 0; for j in 0..<8 { v |= UInt64(r.d[r.i + j]) << (8 * UInt64(j)) }; r.i += 8; out = String(Double(bitPattern: v))
            case (4, 0), (5, 0): out = String(Int64(bitPattern: r.varint()))
            case (6, 0): let v = r.varint(); out = String(Int64(v >> 1) ^ -Int64(v & 1))
            case (7, 0): out = r.varint() != 0 ? "true" : "false"
            default: r.skip(wt)
            }
        }
        return out
    }

    static let wanted: Set<String> = ["building", "transportation", "water", "park", "landcover", "poi"]

    /// Decodifica um tile z/x/y e converte para metros locais em volta de `origin`.
    static func decode(_ data: Data, z: Int, x: Int, y: Int, origin: CLLocationCoordinate2D) -> [TileFeature] {
        var r = Reader([UInt8](data)); var out: [TileFeature] = []
        let n = Double(1 << z)
        let cosLat = cos(origin.latitude * .pi / 180)
        while !r.atEnd {
            let k = r.varint()
            guard k >> 3 == 3, k & 7 == 2 else { r.skip(k & 7); continue }
            var L = Reader(Array(r.bytes()))
            var name = "", keys: [String] = [], vals: [String] = [], feats: [ArraySlice<UInt8>] = [], extent = 4096.0
            while !L.atEnd {
                let kk = L.varint()
                switch (kk >> 3, kk & 7) {
                case (1, 2): name = String(decoding: L.bytes(), as: UTF8.self)
                case (2, 2): feats.append(L.bytes())
                case (3, 2): keys.append(String(decoding: L.bytes(), as: UTF8.self))
                case (4, 2): vals.append(value(L.bytes()))
                case (5, 0): extent = Double(L.varint())
                default: L.skip(kk & 7)
                }
            }
            guard wanted.contains(name) else { continue }
            for fb in feats {
                var F = Reader(Array(fb)); var tags: [String: String] = [:]; var type = 0; var geom: [UInt32] = []
                while !F.atEnd {
                    let kk = F.varint()
                    switch (kk >> 3, kk & 7) {
                    case (2, 2):
                        var T = Reader(Array(F.bytes()))
                        while !T.atEnd { let ki = Int(T.varint()); let vi = Int(T.varint()); if ki < keys.count && vi < vals.count { tags[keys[ki]] = vals[vi] } }
                    case (3, 0): type = Int(F.varint())
                    case (4, 2):
                        var G = Reader(Array(F.bytes())); while !G.atEnd { geom.append(UInt32(truncatingIfNeeded: G.varint())) }
                    default: F.skip(kk & 7)
                    }
                }
                guard type == 2 || type == 3 || (type == 1 && name == "poi") else { continue }
                var rings: [[SIMD2<Float>]] = []; var cur: [SIMD2<Float>] = []
                var cx: Int32 = 0, cy: Int32 = 0, gi = 0
                func toLocal(_ px: Int32, _ py: Int32) -> SIMD2<Float> {
                    let gx = (Double(x) + Double(px) / extent) / n
                    let gy = (Double(y) + Double(py) / extent) / n
                    let lon = gx * 360 - 180
                    let lat = atan(sinh(.pi * (1 - 2 * gy))) * 180 / .pi
                    return SIMD2(Float((lon - origin.longitude) * 111320 * cosLat), Float((lat - origin.latitude) * 110574))
                }
                while gi < geom.count {
                    let cmd = geom[gi] & 7, cnt = Int(geom[gi] >> 3); gi += 1
                    if cmd == 7 { if cur.count > 1 { rings.append(cur) }; cur = []; continue }
                    for _ in 0..<cnt {
                        guard gi + 1 < geom.count else { break }
                        let a = geom[gi], b = geom[gi + 1]; gi += 2
                        cx &+= Int32(bitPattern: (a >> 1)) ^ -Int32(bitPattern: a & 1)
                        cy &+= Int32(bitPattern: (b >> 1)) ^ -Int32(bitPattern: b & 1)
                        if cmd == 1 { if cur.count > 1 || (type == 1 && !cur.isEmpty) { rings.append(cur) }; cur = [] }
                        cur.append(toLocal(cx, cy))
                    }
                }
                if cur.count > 1 { rings.append(cur) }
                if type == 1 && !cur.isEmpty { rings.append(cur) }
                if !rings.isEmpty { out.append(TileFeature(layer: name, type: type, tags: tags, rings: rings)) }
            }
        }
        return out
    }
}

enum TileClient {
    static let tileJSON = URL(string: "https://tiles.openfreemap.org/planet")!
    static let zoom = 14

    static let session: URLSession = {
        let c = URLSessionConfiguration.default
        c.timeoutIntervalForRequest = 12
        c.httpAdditionalHeaders = ["User-Agent": "GatoPescador/1.0 (iOS game)"]
        return URLSession(configuration: c)
    }()

    static func template(forceRefresh: Bool) async throws -> String {
        let key = "ofm_template"
        if !forceRefresh, let t = UserDefaults.standard.string(forKey: key) { return t }
        let (data, _) = try await session.data(from: tileJSON)
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let t = (obj["tiles"] as? [String])?.first else { throw URLError(.cannotParseResponse) }
        UserDefaults.standard.set(t, forKey: key)
        return t
    }

    static func tileIndex(_ c: CLLocationCoordinate2D) -> (Double, Double) {
        let n = Double(1 << zoom)
        let x = (c.longitude + 180) / 360 * n
        let y = (1 - asinh(tan(c.latitude * .pi / 180)) / .pi) / 2 * n
        return (x, y)
    }

    /// Tiles z14 que cobrem um raio em volta do ponto.
    static func tiles(around c: CLLocationCoordinate2D, radius: Double) -> [(Int, Int)] {
        let dLat = radius / 110574, dLon = radius / (111320 * max(0.2, cos(c.latitude * .pi / 180)))
        let (x0, y0) = tileIndex(CLLocationCoordinate2D(latitude: c.latitude + dLat, longitude: c.longitude - dLon))
        let (x1, y1) = tileIndex(CLLocationCoordinate2D(latitude: c.latitude - dLat, longitude: c.longitude + dLon))
        var r: [(Int, Int)] = []
        for x in Int(x0)...Int(x1) { for y in Int(y0)...Int(y1) { r.append((x, y)) } }
        return r
    }

    static func data(x: Int, y: Int) async throws -> Data {
        let cache = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("ofm_\(zoom)_\(x)_\(y).pbf")
        if let attrs = try? FileManager.default.attributesOfItem(atPath: cache.path),
           let date = attrs[.modificationDate] as? Date, Date().timeIntervalSince(date) < 14 * 86400,
           let d = try? Data(contentsOf: cache), !d.isEmpty { return d }
        for attempt in 0..<2 {
            let t = try await template(forceRefresh: attempt > 0)
            let s = t.replacingOccurrences(of: "{z}", with: "\(zoom)").replacingOccurrences(of: "{x}", with: "\(x)").replacingOccurrences(of: "{y}", with: "\(y)")
            guard let url = URL(string: s) else { continue }
            let (d, resp) = try await session.data(from: url)
            if (resp as? HTTPURLResponse)?.statusCode == 200, !d.isEmpty {
                try? d.write(to: cache)
                return d
            }
        }
        throw URLError(.badServerResponse)
    }

    static func fetch(center c: CLLocationCoordinate2D, radius: Double) async throws -> [TileFeature] {
        let list = tiles(around: c, radius: radius)
        return try await withThrowingTaskGroup(of: [TileFeature].self) { g in
            for (x, y) in list {
                g.addTask {
                    let d = try await data(x: x, y: y)
                    return MVT.decode(d, z: zoom, x: x, y: y, origin: c)
                }
            }
            var all: [TileFeature] = []
            for try await f in g { all += f }
            return all
        }
    }
}

enum MeshBuilder {
    static func v3(_ p: SIMD2<Float>, _ y: Float) -> SIMD3<Float> { SIMD3(p.x, y, -p.y) }

    static func triangulate(_ pts: [SIMD2<Float>]) -> [Int] {
        let n = pts.count
        guard n >= 3 else { return [] }
        var area: Float = 0
        for i in 0..<n { let a = pts[i], b = pts[(i + 1) % n]; area += a.x * b.y - b.x * a.y }
        var idx = Array(0..<n)
        if area < 0 { idx.reverse() }
        var out: [Int] = []
        var guardCount = 0
        func cross(_ a: SIMD2<Float>, _ b: SIMD2<Float>, _ c: SIMD2<Float>) -> Float { (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x) }
        while idx.count > 3 && guardCount < n * n {
            guardCount += 1
            var clipped = false
            let c = idx.count
            for i in 0..<c {
                let ia = idx[(i + c - 1) % c], ib = idx[i], ic = idx[(i + 1) % c]
                let a = pts[ia], b = pts[ib], d = pts[ic]
                if cross(a, b, d) <= 1e-6 { continue }
                var inside = false
                for j in idx where j != ia && j != ib && j != ic {
                    let p = pts[j]
                    if cross(a, b, p) >= 0 && cross(b, d, p) >= 0 && cross(d, a, p) >= 0 { inside = true; break }
                }
                if inside { continue }
                out += [ia, ib, ic]
                idx.remove(at: i)
                clipped = true
                break
            }
            if !clipped { break }
        }
        if idx.count == 3 { out += idx }
        return out
    }

    static func roadWidth(_ cls: String) -> Float? {
        switch cls {
        case "motorway", "trunk": return 11
        case "primary": return 9
        case "secondary": return 8
        case "tertiary": return 7
        case "minor", "raceway", "busway": return 5.5
        case "service": return 3.5
        case "path", "track", "pedestrian", "bridleway": return 2.4
        default: return nil
        }
    }

    static func ringArea(_ p: [SIMD2<Float>]) -> Float {
        var a: Float = 0
        for i in 0..<p.count { let u = p[i], v = p[(i + 1) % p.count]; a += u.x * v.y - v.x * u.y }
        return a / 2
    }

    static func polygons(_ rings: [[SIMD2<Float>]]) -> [[SIMD2<Float>]] {
        // Anéis externos: no tile (y para baixo) são horários; em metros com y para cima ficam anti-horários (área > 0).
        rings.map { r in
            var r = r
            if r.count > 1, simd_distance(r[0], r[r.count - 1]) < 0.01 { r.removeLast() }
            return r
        }.filter { $0.count >= 3 && ringArea($0) > 0 }
    }

    static func strip(_ p: [SIMD2<Float>], width: Float, into mesh: inout MeshData) {
        for i in 0..<p.count {
            let a = p[i], b = p[(i + 1) % p.count], d = b - a
            let len = simd_length(d)
            if len < 0.05 || len > 150 { continue }   // ignora bordas cortadas pelo limite do tile
            let n = SIMD2(-d.y, d.x) / len * (width / 2)
            mesh.quad(v3(a + n, 0), v3(a - n, 0), v3(b - n, 0), v3(b + n, 0), SIMD3(0, 1, 0))
        }
    }

    static func hash(_ x: Float, _ y: Float) -> (Float, Float, Float) {
        func f(_ v: Float) -> Float { let r = sin(v) * 43758.5453; return r - floor(r) }
        return (f(x * 12.9898 + y * 78.233), f(x * 39.346 + y * 11.135), f(x * 7.13 + y * 3.97))
    }

    static func inside(_ c: SIMD2<Float>, _ p: [SIMD2<Float>]) -> Bool {
        var ins = false, j = p.count - 1
        for i in 0..<p.count {
            if (p[i].y > c.y) != (p[j].y > c.y), c.x < (p[j].x - p[i].x) * (c.y - p[i].y) / (p[j].y - p[i].y) + p[i].x { ins.toggle() }
            j = i
        }
        return ins
    }

    static func cone(_ m: inout MeshData, _ c: SIMD3<Float>, radius: Float, height: Float, seg: Int = 6) {
        let apex = c + SIMD3(0, height, 0)
        for k in 0..<seg {
            let a0 = Float(k) / Float(seg) * 2 * .pi, a1 = Float(k + 1) / Float(seg) * 2 * .pi
            let p0 = c + SIMD3(cos(a0) * radius, 0, sin(a0) * radius), p1 = c + SIMD3(cos(a1) * radius, 0, sin(a1) * radius)
            let nrm = simd_normalize(simd_cross(p1 - p0, apex - p0))
            m.tri(p0, p1, apex, nrm.y < 0 ? -nrm : nrm)
        }
    }

    static func tree(_ m: inout WorldMeshes, at c: SIMD2<Float>, size k: Float) {
        let base = v3(c, 0)
        let w: Float = 0.25 * k, th: Float = 1.6 * k
        for q in 0..<4 {
            let a0 = Float(q) * .pi / 2 + .pi / 4, a1 = a0 + .pi / 2
            let p0 = base + SIMD3(cos(a0) * w, 0, sin(a0) * w), p1 = base + SIMD3(cos(a1) * w, 0, sin(a1) * w)
            m.trunks.quad(p0, p1, p1 + SIMD3(0, th, 0), p0 + SIMD3(0, th, 0), SIMD3(cos((a0 + a1) / 2), 0, sin((a0 + a1) / 2)))
        }
        cone(&m.leaves, base + SIMD3(0, th * 0.7, 0), radius: 1.9 * k, height: 3.2 * k)
        cone(&m.leaves, base + SIMD3(0, th * 0.7 + 2.0 * k, 0), radius: 1.35 * k, height: 2.6 * k)
    }

    static func scatterTrees(_ p: [SIMD2<Float>], step: Float, into m: inout WorldMeshes, count: inout Int) {
        guard count < GFX.treeCap, p.count >= 3 else { return }
        var mn = p[0], mx = p[0]
        for q in p { mn = simd_min(mn, q); mx = simd_max(mx, q) }
        mn = simd_max(mn, SIMD2(-230, -230)); mx = simd_min(mx, SIMD2(230, 230))
        var x = mn.x
        while x < mx.x {
            var y = mn.y
            while y < mx.y {
                let h = hash(x, y)
                let c = SIMD2(x + h.0 * step * 0.8, y + h.1 * step * 0.8)
                let d = simd_length(c)
                if d > 5 && d < 230 && count < GFX.treeCap && inside(c, p) {
                    tree(&m, at: c, size: 0.8 + h.2 * 0.6); count += 1
                }
                y += step
            }
            x += step
        }
    }

    static func shadowVector(_ period: TimeOfDay) -> (SIMD2<Float>, Float)? {
        switch period {
        case .morning: return (simd_normalize(SIMD2(-1, 0.25)), 0.7)
        case .afternoon: return (simd_normalize(SIMD2(0.35, -0.9)), 0.4)
        case .sunset: return (simd_normalize(SIMD2(1, 0.1)), 1.5)
        case .night: return nil
        }
    }

    static func build(_ feats: [TileFeature], maxDist: Float, period: TimeOfDay = .afternoon) -> WorldMeshes {
        var m = WorldMeshes()
        var trees = 0
        func near(_ r: [SIMD2<Float>]) -> Bool { r.contains { simd_length($0) < maxDist } }
        func fill(_ pts: [SIMD2<Float>], into mesh: inout MeshData, y: Float) {
            let tr = triangulate(pts)
            for k in stride(from: 0, to: tr.count, by: 3) { mesh.tri(v3(pts[tr[k]], y), v3(pts[tr[k + 1]], y), v3(pts[tr[k + 2]], y), SIMD3(0, 1, 0)) }
        }
        var buildings: [(Float, [SIMD2<Float>], Float)] = []
        for f in feats {
            switch f.layer {
            case "transportation":
                guard f.type == 2, let w = roadWidth(f.tags["class"] ?? "") else { continue }
                for pts in f.rings where near(pts) {
                    for i in 0..<(pts.count - 1) {
                        let a = pts[i], b = pts[i + 1], d = b - a
                        let len = simd_length(d)
                        if len < 0.05 { continue }
                        let nrm = SIMD2(-d.y, d.x) / len * (w / 2)
                        m.roads.quad(v3(a + nrm, 0), v3(a - nrm, 0), v3(b - nrm, 0), v3(b + nrm, 0), SIMD3(0, 1, 0))
                    }
                }
            case "water":
                guard f.type == 3 else { continue }
                for p in polygons(f.rings) where p.count < 4000 {
                    fill(p, into: &m.water, y: 0)
                    if near(p) {
                        strip(p, width: 9, into: &m.sand)
                        strip(p, width: 6, into: &m.shallow)
                        strip(p, width: 1.1, into: &m.foam)
                    }
                }
            case "park", "landcover":
                guard f.type == 3 else { continue }
                let cls = f.tags["class"] ?? ""
                if f.layer == "landcover" && !["grass", "wood", "farmland"].contains(cls) { continue }
                for p in polygons(f.rings) where near(p) && p.count < 4000 {
                    fill(p, into: &m.parks, y: 0)
                    if f.layer == "park" || cls == "wood" { scatterTrees(p, step: cls == "wood" ? 11 : 16, into: &m, count: &trees) }
                }
            case "building":
                guard f.type == 3, f.tags["hide_3d"] != "true" else { continue }
                var h = Float(f.tags["render_height"] ?? "") ?? 0
                for p in polygons(f.rings) {
                    let cen = p.reduce(SIMD2<Float>.zero, +) / Float(p.count)
                    let dist = simd_length(cen)
                    guard dist < maxDist else { continue }
                    if h <= 0 { h = 5 + Float(Int(abs(cen.x * 7 + cen.y * 13)) % 9) * 1.3 }
                    buildings.append((dist, p, min(max(h, 4), 120)))
                }
            default: break
            }
        }
        buildings.sort { $0.0 < $1.0 }
        for (_, pts, h) in buildings.prefix(1500) {
            let n = pts.count
            for i in 0..<n {
                let a = pts[i], b = pts[(i + 1) % n], e = b - a
                let l = simd_length(e)
                if l < 0.05 { continue }
                m.walls.quad(v3(a, 0), v3(b, 0), v3(b, h), v3(a, h), SIMD3<Float>(e.y, 0, e.x) / l)
            }
            fill(pts, into: &m.roofs, y: h)
        }
        // sombras projetadas: só as paredes de costas para o sol varrem o chão
        if let (dir, k) = shadowVector(period) {
            for (dist, pts, h) in buildings.prefix(900) where dist < 160 {
                let sv = dir * min(h * k, 45)
                let n = pts.count
                for i in 0..<n {
                    let a = pts[i], b = pts[(i + 1) % n], e = b - a
                    if simd_dot(SIMD2(e.y, -e.x), dir) <= 0 { continue }
                    m.shadows.quad(v3(a, 0), v3(b, 0), v3(b + sv, 0), v3(a + sv, 0), SIMD3(0, 1, 0))
                }
            }
        }
        return m
    }
}

#endif
