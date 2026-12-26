import Foundation
import CoreLocation
import simd

/// Tipos de loja local. Só o ramo aparece no jogo: nunca o nome nem o endereço reais.
nonisolated enum ShopCategory: String, CaseIterable, Sendable {
    case moda, eletronicos, brinquedos, mercado, aventura

    var title: String {
        switch self {
        case .moda: "Boutique do Gato"
        case .eletronicos: "Oficina Sonora"
        case .brinquedos: "Baú de Brinquedos"
        case .mercado: "Empório das Iscas"
        case .aventura: "Toca da Aventura"
        }
    }
    var icon: String {
        switch self {
        case .moda: "tshirt.fill"
        case .eletronicos: "headphones"
        case .brinquedos: "teddybear.fill"
        case .mercado: "basket.fill"
        case .aventura: "figure.hiking"
        }
    }
    var color: UInt {
        switch self {
        case .moda: 0xE94F9B
        case .eletronicos: 0x13A4F0
        case .brinquedos: 0xB445C4
        case .mercado: 0x2F9E44
        case .aventura: 0xF08C2E
        }
    }

    /// Ramo da loja no OpenStreetMap.
    init?(osm: String) {
        switch osm {
        case "clothes", "shoes", "boutique", "fashion", "fashion_accessories", "bag", "jewelry", "jewellery", "cosmetics", "beauty", "watches": self = .moda
        case "electronics", "mobile_phone", "computer", "appliance", "hifi", "music", "musical_instrument", "radiotechnics": self = .eletronicos
        case "toys", "games", "video_games", "books", "gift", "stationery", "baby_goods", "variety_store": self = .brinquedos
        case "supermarket", "convenience", "bakery", "confectionery", "greengrocer", "grocery", "deli", "chocolate": self = .mercado
        case "sports", "outdoor", "hardware", "doityourself", "bicycle", "fishing", "department_store": self = .aventura
        default: return nil
        }
    }
}

nonisolated struct LocalShop: Identifiable, Sendable {
    let id: String
    let category: ShopCategory
    let coordinate: CLLocationCoordinate2D
    static let range = 60.0
    func distance(from c: CLLocationCoordinate2D) -> Double {
        CLLocation(latitude: c.latitude, longitude: c.longitude)
            .distance(from: CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude))
    }
}

/// Lojas e shoppings tirados do mesmo mapa que desenha as ruas.
nonisolated struct Places: Sendable {
    var origin = CLLocationCoordinate2D()
    var shops: [LocalShop] = []
    var malls: [SIMD2<Float>] = []
    var mallBuildings: [[[SIMD2<Float>]]] = []

    static func make(_ feats: [TileFeature], origin: CLLocationCoordinate2D) -> Places {
        var places = Places(origin: origin)
        var seen = Set<String>()
        var found: [(Float, LocalShop)] = []
        for f in feats where f.layer == "poi" {
            guard let p = f.rings.first?.first, let kind = f.tags["subclass"] else { continue }
            if kind == "mall" { places.malls.append(p); continue }
            guard let category = ShopCategory(osm: kind) else { continue }
            let c = places.coordinate(p)
            // Uma loja de cada ramo por quarteirão (~90 m), para o mapa não lotar.
            let id = "\(category.rawValue)_\(Int(floor(c.latitude / 0.0008)))_\(Int(floor(c.longitude / 0.0008)))"
            guard seen.insert(id).inserted else { continue }
            found.append((simd_length(p), LocalShop(id: id, category: category, coordinate: c)))
        }
        places.shops = found.sorted { $0.0 < $1.0 }.prefix(24).map(\.1)
        for f in feats where f.layer == "building" && f.type == 3 {
            if places.malls.contains(where: { contains(f.rings, $0) }) { places.mallBuildings.append(f.rings) }
        }
        return places
    }

    func coordinate(_ p: SIMD2<Float>) -> CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: origin.latitude + Double(p.y) / 110574,
                               longitude: origin.longitude + Double(p.x) / (111320 * cos(origin.latitude * .pi / 180)))
    }

    private func local(_ c: CLLocationCoordinate2D) -> SIMD2<Float> {
        SIMD2(Float((c.longitude - origin.longitude) * 111320 * cos(origin.latitude * .pi / 180)),
              Float((c.latitude - origin.latitude) * 110574))
    }

    /// O jogador está dentro de um shopping?
    func isIndoor(_ c: CLLocationCoordinate2D) -> Bool {
        let p = local(c)
        if mallBuildings.contains(where: { Places.contains($0, p) }) { return true }
        return malls.contains { simd_distance($0, p) < 45 }
    }

    private static func contains(_ rings: [[SIMD2<Float>]], _ p: SIMD2<Float>) -> Bool {
        var inside = false
        for ring in rings where ring.count > 2 {
            var j = ring.count - 1
            for i in 0..<ring.count {
                let a = ring[i], b = ring[j]
                if (a.y > p.y) != (b.y > p.y), p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x { inside.toggle() }
                j = i
            }
        }
        return inside
    }
}

/// Rachaduras no piso: os "lagos" de dentro do shopping, sempre nos mesmos lugares.
enum CrackGenerator {
    static let range = 25.0

    static func cracks(around c: CLLocationCoordinate2D) -> [Lake] {
        let cell = 0.0004 // ~44 m
        let cy = Int(floor(c.latitude / cell)), cx = Int(floor(c.longitude / cell))
        var out: [Lake] = []
        for dy in -3...3 {
            for dx in -3...3 {
                let x = cx + dx, y = cy + dy
                var h = UInt64(bitPattern: Int64(x &* 73_856_093 ^ y &* 19_349_663))
                h = h &* 0x9E3779B97F4A7C15
                h ^= h >> 31
                guard h % 100 < 45 else { continue }
                let fx = 0.2 + 0.6 * Double((h >> 8) % 1000) / 1000
                let fy = 0.2 + 0.6 * Double((h >> 24) % 1000) / 1000
                let coord = CLLocationCoordinate2D(latitude: (Double(y) + fy) * cell, longitude: (Double(x) + fx) * cell)
                let crack = Lake(id: "crack_\(x)_\(y)", name: "Rachadura Misteriosa", coordinate: coord)
                if crack.distance(from: c) <= 130 { out.append(crack) }
            }
        }
        return out
    }
}

extension Lake {
    var isCrack: Bool { id.hasPrefix("crack_") }
}
