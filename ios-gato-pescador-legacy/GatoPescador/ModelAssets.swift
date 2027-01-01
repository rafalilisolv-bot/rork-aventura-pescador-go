// LEGACY_DISABLED: original 3D/modern implementation kept for reference. Not compiled in iOS 9 legacy target.
#if false
import SceneKit
import UIKit

/// Modelos 3D (USDZ) do gato e dos peixes especiais. Sem o arquivo, o jogo usa o desenho por código.
enum ModelAssets {
    private static let fishFiles = [
        "melodia": "musical_orange_fish",
        "arcoiris": "rainbow_fish",
        "dragao": "purple_dragonfish",
        "cristal": "crystal_emperor_fish",
    ]
    private static var fishCache: [String: SCNNode] = [:]

    /// Peixe virado para +x, centralizado na origem.
    static func fish(_ id: String) -> SCNNode? {
        if fishCache[id] == nil {
            guard let file = fishFiles[id], let model = load(file), let box = bounds(model) else { return nil }
            let size = box.max - box.min
            let scale = min(1.6 / max(size.x, size.z), 1.3 / size.y)
            model.simdPosition = -(box.min + box.max) / 2
            let fit = SCNNode()
            fit.simdScale = SIMD3(repeating: scale)
            fit.addChildNode(model)
            let turn = SCNNode()
            turn.eulerAngles.y = .pi / 2 // o modelo olha para +z
            turn.addChildNode(fit)
            // A Melodia foi modelada de pé: inclina para parecer que está nadando.
            let tilt = SCNNode()
            tilt.eulerAngles.z = id == "melodia" ? -0.7 : 0
            tilt.addChildNode(turn)
            fishCache[id] = tilt
        }
        guard let copy = fishCache[id]?.clone() else { return nil }
        // Geometria e materiais próprios: a silhueta não pode escurecer as outras cópias.
        copy.enumerateHierarchy { n, _ in
            guard let g = n.geometry?.copy() as? SCNGeometry else { return }
            g.materials = g.materials.compactMap { $0.copy() as? SCNMaterial }
            n.geometry = g
        }
        let root = SCNNode()
        root.addChildNode(copy)
        return root
    }

    /// Gato olhando para +z, pés em y = 0. Nunca é clonado: o esqueleto não sobrevive à cópia.
    static func cat(height: Float = 3.6) -> SCNNode? {
        guard let model = load("blue_cat_fisherman-anim-idle-3") else { return nil }
        // Os USDZ animados usam Z para cima e o SceneKit não converte: levanta antes de medir.
        let upright = SCNNode()
        upright.eulerAngles.x = -.pi / 2
        upright.addChildNode(model)
        let holder = SCNNode()
        holder.addChildNode(upright)
        guard let box = bounds(holder) else { return nil }
        let scale = height / (box.max.y - box.min.y)
        holder.simdPosition = SIMD3(-(box.min.x + box.max.x) / 2, -box.min.y, -(box.min.z + box.max.z) / 2)
        let fit = SCNNode()
        fit.simdScale = SIMD3(repeating: scale)
        fit.addChildNode(holder)
        // "catModel" balança ao andar; a escala fica no filho.
        let walker = SCNNode()
        walker.name = "catModel"
        walker.addChildNode(fit)
        let root = SCNNode()
        root.addChildNode(walker)
        for (_, player) in players(model) {
            player.animation.repeatCount = .greatestFiniteMagnitude
            player.play()
        }
        add("victory-cheer", key: "cheer", to: model)
        add("big-wave-hello", key: "wave", to: model)
        return root
    }

    /// Toca "cheer" ou "wave" uma vez por cima da animação parada.
    static func play(_ key: String, on cat: SCNNode, after delay: TimeInterval = 0) {
        cat.runAction(.sequence([.wait(duration: delay), .run { node in
            node.enumerateHierarchy { n, _ in n.animationPlayer(forKey: key)?.play() }
        }]))
    }

    private static func add(_ file: String, key: String, to model: SCNNode) {
        guard let source = load("blue_cat_fisherman-anim-\(file)") else { return }
        for (name, player) in players(source) {
            guard let target = model.name == name ? model : model.childNode(withName: name, recursively: true) else { continue }
            let animation = player.animation
            animation.repeatCount = 1
            animation.blendInDuration = 0.25
            animation.blendOutDuration = 0.35
            animation.isRemovedOnCompletion = false
            let copy = SCNAnimationPlayer(animation: animation)
            target.addAnimationPlayer(copy, forKey: key)
            copy.stop()
        }
    }

    private static func players(_ root: SCNNode) -> [(String, SCNAnimationPlayer)] {
        var found: [(String, SCNAnimationPlayer)] = []
        root.enumerateHierarchy { n, _ in
            for k in n.animationKeys {
                if let p = n.animationPlayer(forKey: k) { found.append((n.name ?? "", p)) }
            }
        }
        return found
    }

    private static func load(_ file: String) -> SCNNode? {
        guard let url = Bundle.main.url(forResource: file, withExtension: "usdz"),
              let scene = try? SCNScene(url: url) else { return nil }
        let root = SCNNode()
        for child in scene.rootNode.childNodes { root.addChildNode(child) }
        root.enumerateHierarchy { n, _ in
            n.camera = nil
            n.light = nil
            // Phong lê bem as luzes simples das cenas (sem mapa de ambiente para PBR).
            for m in n.geometry?.materials ?? [] { m.lightingModel = .phong }
        }
        return root
    }

    /// Caixa do modelo na pose de repouso, inclusive malhas com esqueleto.
    private static func bounds(_ root: SCNNode) -> (min: SIMD3<Float>, max: SIMD3<Float>)? {
        var lo = SIMD3<Float>(repeating: .greatestFiniteMagnitude), hi = -lo
        var found = false
        root.enumerateHierarchy { n, _ in
            guard let g = n.geometry else { return }
            var m = n.simdWorldTransform
            if let s = n.skinner, let bone = s.bones.first, let inverse = s.boneInverseBindTransforms?.first {
                m = bone.simdWorldTransform * simd_float4x4(inverse.scnMatrix4Value) * simd_float4x4(s.baseGeometryBindTransform)
            }
            let (a, b) = g.boundingBox
            for x in [a.x, b.x] {
                for y in [a.y, b.y] {
                    for z in [a.z, b.z] {
                        let p = m * SIMD4<Float>(x, y, z, 1)
                        let v = SIMD3(p.x, p.y, p.z)
                        lo = simd_min(lo, v)
                        hi = simd_max(hi, v)
                        found = true
                    }
                }
            }
        }
        return found ? (lo, hi) : nil
    }
}

#endif
