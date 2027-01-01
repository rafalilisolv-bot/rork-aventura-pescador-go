// LEGACY_DISABLED: original 3D/modern implementation kept for reference. Not compiled in iOS 9 legacy target.
#if false
import SceneKit
import SwiftUI
import CoreLocation

@Observable
final class WorldState {
    var yaw: Double = 0
    var status: String?
    var shops: [LocalShop] = []
    var indoor = false
}

@MainActor
final class WorldController: NSObject {
    let state = WorldState()
    let view = SCNView()
    var onSelect: ((String) -> Void)?

    private let scene = SCNScene()
    private let content = SCNNode()
    private let lakesNode = SCNNode()
    private let shopsNode = SCNNode()
    private let indoorNode = SCNNode()
    private var places = Places()
    private var shopSig = ""
    private let playerRoot = SCNNode()
    private let catNode = PlayerModel.build()
    private let pivot = SCNNode()
    private let camNode = SCNNode()
    private let ambient = SCNNode()
    private let sun = SCNNode()
    private var anchor: CLLocationCoordinate2D?
    private var lastPlayer: CLLocationCoordinate2D?
    private var lakeSig = ""
    private var token = 0
    private var yaw: Double = 0
    private var dist: Double = 26
    private var walking = false
    private var walkTask: Task<Void, Never>?
    private var lastLook = ""
    private var selected: String?

    private let mGround = FishBuilder.material(.gray), mPark = FishBuilder.material(.gray), mWater = FX.waterMaterial()
    private let mRoad = FishBuilder.material(.gray), mWall = FishBuilder.material(.gray), mRoof = FishBuilder.material(.gray)
    private let mSand = FishBuilder.material(.gray), mShallow = FX.glowMaterial(.cyan), mFoam = FX.glowMaterial(.white)
    private let mShadow = FX.glowMaterial(.black), mTrunk = FishBuilder.material(.brown), mLeaf = FishBuilder.material(.green)
    private var lastFeats: [TileFeature] = []
    private var lastPeriod: TimeOfDay = .afternoon
    private var focusTask: Task<Void, Never>?

    override init() {
        super.init()
        for m in [mGround, mPark, mWater, mRoad, mWall, mRoof, mSand, mShallow, mFoam, mShadow, mTrunk, mLeaf] { m.isDoubleSided = true }
        for m in [mPark, mWater, mRoad, mSand, mShallow, mFoam, mShadow] { m.readsFromDepthBuffer = false; m.writesToDepthBuffer = false }
        mShadow.transparency = 0.26
        mSand.specular.contents = UIColor.black; mPark.specular.contents = UIColor.black
        let root = scene.rootNode
        let ground = SCNNode(geometry: SCNPlane(width: 4000, height: 4000))
        ground.geometry?.materials = [mGround]
        ground.eulerAngles.x = -.pi / 2
        ground.renderingOrder = -10
        root.addChildNode(ground)
        root.addChildNode(content); root.addChildNode(lakesNode); root.addChildNode(shopsNode); root.addChildNode(playerRoot)
        let floor = SCNPlane(width: 1200, height: 1200)
        floor.materials = [CrackLandmark.floorMaterial(repeats: 100)]
        let floorNode = SCNNode(geometry: floor)
        floorNode.eulerAngles.x = -.pi / 2
        floorNode.position.y = 0.06
        floorNode.renderingOrder = -2
        indoorNode.addChildNode(floorNode)
        indoorNode.isHidden = true
        root.addChildNode(indoorNode)

        ambient.light = SCNLight(); ambient.light?.type = .ambient
        sun.light = SCNLight(); sun.light?.type = .directional
        sun.eulerAngles = SCNVector3(-0.9, 0.6, 0)
        root.addChildNode(ambient); root.addChildNode(sun)

        catNode.scale = SCNVector3(1.3, 1.3, 1.3)
        catNode.eulerAngles.y = 0.5
        playerRoot.addChildNode(catNode)
        ModelAssets.play("wave", on: catNode, after: 1.2)
        let white = SCNMaterial(); white.lightingModel = .constant; white.diffuse.contents = UIColor.white
        let r1 = SCNNode(geometry: SCNTorus(ringRadius: 2.6, pipeRadius: 0.07)); r1.geometry?.materials = [white]; r1.position.y = 0.08
        let purple = SCNMaterial(); purple.lightingModel = .constant; purple.diffuse.contents = UIColor(hex: 0xC9A0FF)
        let r2 = SCNNode(geometry: SCNTorus(ringRadius: 6, pipeRadius: 0.1)); r2.geometry?.materials = [purple]; r2.position.y = 0.08
        r2.runAction(.repeatForever(.sequence([.scale(to: 1.25, duration: 1.4), .scale(to: 1, duration: 1.4)])))
        playerRoot.addChildNode(r1); playerRoot.addChildNode(r2)
        let blob = FX.disc(FX.blobShadow, size: 4.2, y: 0.07)
        playerRoot.addChildNode(blob)
        let glowRing = FX.ripple(radius: 2.4, grow: 2.6, duration: 2.2, delay: 0, color: UIColor(hex: 0xBFE9FF))
        glowRing.position.y = 0.12
        playerRoot.addChildNode(glowRing)

        playerRoot.addChildNode(pivot)
        camNode.camera = SCNCamera()
        camNode.camera?.fieldOfView = 75
        camNode.camera?.zNear = 0.5
        camNode.camera?.zFar = 1800
        if GFX.high {
            let cam = camNode.camera!
            cam.wantsHDR = true
            cam.wantsExposureAdaptation = false
            cam.bloomIntensity = 0.7
            cam.bloomThreshold = 0.92
            cam.bloomBlurRadius = 9
            cam.vignettingIntensity = 0.35
            cam.vignettingPower = 1.2
            cam.saturation = 1.12
            cam.contrast = 0.06
        }
        pivot.addChildNode(camNode)
        applyCamera()

        view.scene = scene
        view.pointOfView = camNode
        view.antialiasingMode = GFX.msaa
        view.rendersContinuously = true
        scene.fogStartDistance = 80
        scene.fogEndDistance = 650
        scene.fogDensityExponent = 1.2

        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        view.addGestureRecognizer(pan); view.addGestureRecognizer(pinch); view.addGestureRecognizer(tap)
        setAppearance(.night, .clear)
    }

    // MARK: Camera
    private func applyCamera() {
        let pitch = 32.0 * .pi / 180
        pivot.eulerAngles.y = Float(yaw)
        camNode.position = SCNVector3(0, Float(dist * sin(pitch)), Float(dist * cos(pitch) - 9))
        camNode.eulerAngles = SCNVector3(Float(-pitch), 0, 0)
        state.yaw = yaw
    }

    func recenter() { yaw = 0; dist = 26; applyCamera() }

    @objc private func handlePan(_ g: UIPanGestureRecognizer) {
        let t = g.translation(in: view)
        yaw -= Double(t.x) * 0.006
        g.setTranslation(.zero, in: view)
        applyCamera()
    }
    @objc private func handlePinch(_ g: UIPinchGestureRecognizer) {
        dist = min(70, max(14, dist / Double(g.scale)))
        g.scale = 1
        applyCamera()
    }
    @objc private func handleTap(_ g: UITapGestureRecognizer) {
        let hits = view.hitTest(g.location(in: view), options: [.searchMode: SCNHitTestSearchMode.all.rawValue])
        for h in hits {
            var n: SCNNode? = h.node
            while let c = n {
                if let name = c.name, name.hasPrefix("lake:") { onSelect?(String(name.dropFirst(5))); return }
                if let name = c.name, name.hasPrefix("shop:") { onSelect?(name); return }
                n = c.parent
            }
        }
    }

    // MARK: Appearance
    func setAppearance(_ period: TimeOfDay, _ weather: WeatherKind) {
        let key = "\(period.rawValue)-\(weather.rawValue)"
        guard key != lastLook else { return }
        lastLook = key
        let p = WorldPalette.make(period, weather)
        mGround.diffuse.contents = p.ground; mPark.diffuse.contents = p.park; mWater.diffuse.contents = p.water
        mRoad.diffuse.contents = p.road; mWall.diffuse.contents = p.wall; mRoof.diffuse.contents = p.roof
        let night = period == .night
        let sky = WorldPalette.skyImage(period, weather)
        FX.setWater(mWater, color: p.water, sky: sky)
        mWater.emission.intensity = night ? 0.9 : 0.5
        mSand.diffuse.contents = WorldPalette.mixc(UIColor(hex: 0xEBD9A4), p.ground, night ? 0.7 : 0.15)
        mShallow.diffuse.contents = WorldPalette.mixc(UIColor(hex: 0x58E0D0), p.water, night ? 0.6 : 0.1).withAlphaComponent(0.5)
        mFoam.diffuse.contents = WorldPalette.mixc(.white, p.water, night ? 0.4 : 0).withAlphaComponent(0.85)
        mLeaf.diffuse.contents = WorldPalette.mixc(p.park, UIColor(hex: 0x2F8F4E), 0.55)
        mTrunk.diffuse.contents = WorldPalette.mixc(UIColor(hex: 0x7A5636), p.ground, night ? 0.6 : 0.1)
        mShadow.transparency = night ? 0 : 0.26
        if lastPeriod != period {
            lastPeriod = period
            if !lastFeats.isEmpty { rebuildForPeriod() }
        }
        ambient.light?.color = p.ambient; ambient.light?.intensity = p.ambientI
        sun.light?.color = p.sun; sun.light?.intensity = p.sunI
        scene.background.contents = sky
        scene.fogColor = p.fog
        scene.fogEndDistance = p.fogEnd
    }

    // MARK: Sync
    private func local(_ c: CLLocationCoordinate2D) -> SCNVector3 {
        guard let a = anchor else { return SCNVector3Zero }
        let e = (c.longitude - a.longitude) * 111320 * cos(a.latitude * .pi / 180)
        let n = (c.latitude - a.latitude) * 110574
        return SCNVector3(Float(e), 0, Float(-n))
    }

    func sync(player c: CLLocationCoordinate2D, lakes: [Lake], selectedID: String?) {
        var reanchored = false
        if let a = anchor {
            if CLLocation(latitude: a.latitude, longitude: a.longitude).distance(from: CLLocation(latitude: c.latitude, longitude: c.longitude)) > 250 {
                anchor = c; reanchored = true
            }
        } else { anchor = c; reanchored = true }
        if reanchored { startLoad(c) }

        let p = local(c)
        if reanchored { playerRoot.removeAllActions(); playerRoot.position = p }
        else {
            let cur = playerRoot.position
            let dx = p.x - cur.x, dz = p.z - cur.z
            if dx * dx + dz * dz > 0.25 {
                catNode.runAction(.rotateTo(x: 0, y: CGFloat(atan2(dx, dz)), z: 0, duration: 0.3, usesShortestUnitArc: true))
                playerRoot.runAction(.move(to: p, duration: 1.0), forKey: "move")
                setWalking(true)
            }
        }
        lastPlayer = c
        updatePlaces(c)
        indoorNode.position = SCNVector3(p.x - p.x.truncatingRemainder(dividingBy: 12), 0, p.z - p.z.truncatingRemainder(dividingBy: 12))

        let sig = lakes.map { "\($0.id)\($0.isCrack && $0.distance(from: c) <= CrackGenerator.range)" }.joined(separator: ",") + "@\(anchor?.latitude ?? 0),\(anchor?.longitude ?? 0)"
        if sig != lakeSig {
            lakeSig = sig
            lakesNode.childNodes.forEach { $0.removeFromParentNode() }
            for l in lakes {
                var pos = local(l.coordinate)
                let d = sqrt(pos.x * pos.x + pos.z * pos.z)
                guard d > 0.1 else { continue }
                if l.isCrack {
                    let node = CrackLandmark.build(l, reachable: l.distance(from: c) <= CrackGenerator.range)
                    node.position = pos
                    lakesNode.addChildNode(node)
                    continue
                }
                if d > 380 { let k = 380 / d; pos.x *= k; pos.z *= k }
                let node = LakeLandmark.build(l, reachable: l.distance(from: c) <= LakeGenerator.radius)
                node.position = pos
                lakesNode.addChildNode(node)
            }
        }
        if selected != selectedID || reanchored {
            selected = selectedID
            focus(on: selectedID != nil)
        }
        for n in lakesNode.childNodes {
            let s: CGFloat = n.name == "lake:\(selectedID ?? "")" ? 1.3 : 1
            n.runAction(.scale(to: s, duration: 0.2))
        }
    }

    /// Atualiza as lojas do mapa e percebe se o jogador entrou num shopping.
    private func updatePlaces(_ c: CLLocationCoordinate2D) {
        let indoor = places.isIndoor(c)
        if indoor != state.indoor { state.indoor = indoor }
        indoorNode.isHidden = !indoor
        content.isHidden = indoor
        let sig = places.shops.map(\.id).joined(separator: ",") + "@\(anchor?.latitude ?? 0),\(anchor?.longitude ?? 0)"
        guard sig != shopSig else { return }
        shopSig = sig
        shopsNode.childNodes.forEach { $0.removeFromParentNode() }
        for shop in places.shops {
            let node = ShopLandmark.build(shop)
            node.position = local(shop.coordinate)
            shopsNode.addChildNode(node)
        }
        state.shops = places.shops
    }

    /// Aproxima suavemente a câmera ao selecionar um lago e volta ao soltar.
    private func focus(on: Bool) {
        focusTask?.cancel()
        let from = dist, to: Double = on ? min(dist, 19) : max(dist, 26)
        guard abs(from - to) > 0.5 else { return }
        focusTask = Task { [weak self] in
            let steps = 24
            for i in 1...steps {
                try? await Task.sleep(for: .milliseconds(16))
                guard !Task.isCancelled, let self else { return }
                let t = Double(i) / Double(steps), e = t * t * (3 - 2 * t)
                self.dist = from + (to - from) * e
                self.applyCamera()
            }
        }
    }

    private func rebuildForPeriod() {
        let feats = lastFeats, period = lastPeriod
        Task { [weak self] in
            let meshes = await Task.detached { MeshBuilder.build(feats, maxDist: 520, period: period) }.value
            self?.apply(meshes)
        }
    }

    private func faceCamera() {
        let a = SCNAction.rotateTo(x: 0, y: 0.5, z: 0, duration: 0.5, usesShortestUnitArc: true)
        catNode.runAction(a)
    }

    private func setWalking(_ w: Bool) {
        if w { PlayerModel.setWalking(catNode, true) }
        walkTask?.cancel()
        walkTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.6))
            guard !Task.isCancelled, let self else { return }
            PlayerModel.setWalking(self.catNode, false)
            self.faceCamera()
        }
    }

    // MARK: Load
    private func startLoad(_ c: CLLocationCoordinate2D, attempt: Int = 0) {
        token += 1
        let my = token
        state.status = "Carregando mapa…"
        Task { [weak self] in
            do {
                let feats = try await TileClient.fetch(center: c, radius: 520)
                let period = self?.lastPeriod ?? .afternoon
                let meshes = await Task.detached { MeshBuilder.build(feats, maxDist: 520, period: period) }.value
                guard let self, self.token == my else { return }
                self.lastFeats = feats
                self.places = Places.make(feats, origin: c)
                if let player = self.lastPlayer { self.updatePlaces(player) }
                self.apply(meshes)
                self.state.status = nil
            } catch {
                guard let self, self.token == my else { return }
                self.state.status = "Sem mapa, tentando de novo…"
                if attempt < 20 {
                    try? await Task.sleep(for: .seconds(3))
                    if self.token == my { self.startLoad(c, attempt: attempt + 1) }
                }
            }
        }
    }

    private func apply(_ w: WorldMeshes) {
        content.childNodes.forEach { $0.removeFromParentNode() }
        func add(_ m: MeshData, _ mat: SCNMaterial, _ order: Int, y: Float = 0, uv: Float = 0, shade: Float = 0) -> SCNNode? {
            guard !m.isEmpty else { return nil }
            let g = FX.geometry(m, uvScale: uv, shadeHeight: shade); g.materials = [mat]
            let n = SCNNode(geometry: g); n.renderingOrder = order; n.position.y = y
            content.addChildNode(n)
            return n
        }
        _ = add(w.parks, mPark, -9, y: 0.02)
        _ = add(w.sand, mSand, -8, y: 0.025)
        _ = add(w.water, mWater, -7, y: 0.03, uv: 14)
        _ = add(w.shallow, mShallow, -6, y: 0.035)
        if let foam = add(w.foam, mFoam, -5, y: 0.04) {
            foam.runAction(.repeatForever(.sequence([.fadeOpacity(to: 0.45, duration: 1.4), .fadeOpacity(to: 1, duration: 1.4)])))
        }
        _ = add(w.roads, mRoad, -4, y: 0.05)
        _ = add(w.shadows, mShadow, -3, y: 0.06)
        _ = add(w.trunks, mTrunk, 0)
        _ = add(w.leaves, mLeaf, 0, shade: 9)
        _ = add(w.walls, mWall, 0, shade: 14)
        _ = add(w.roofs, mRoof, 0)
    }
}

struct WorldView: UIViewRepresentable {
    let controller: WorldController
    func makeUIView(context: Context) -> SCNView { controller.view }
    func updateUIView(_ uiView: SCNView, context: Context) {}
}

#endif
