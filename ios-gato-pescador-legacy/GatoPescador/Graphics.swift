// LEGACY_DISABLED: original 3D/modern implementation kept for reference. Not compiled in iOS 9 legacy target.
#if false
import SceneKit
import UIKit

/// Qualidade gráfica adaptativa: aparelhos com mais memória ganham HDR/bloom e malhas mais finas.
enum GFX {
    static let high: Bool = ProcessInfo.processInfo.physicalMemory >= 5_000_000_000
    static var segments: Int { high ? 48 : 24 }
    static var msaa: SCNAntialiasingMode { high ? .multisampling4X : .multisampling2X }
    static var treeCap: Int { 220 }
}

enum FX {
    // MARK: Imagens procedurais
    static let dot: UIImage = UIGraphicsImageRenderer(size: CGSize(width: 64, height: 64)).image { ctx in
        let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor.white.cgColor, UIColor.white.withAlphaComponent(0).cgColor] as CFArray, locations: [0, 1])!
        ctx.cgContext.drawRadialGradient(g, startCenter: CGPoint(x: 32, y: 32), startRadius: 0, endCenter: CGPoint(x: 32, y: 32), endRadius: 32, options: [])
    }

    static let bubble: UIImage = UIGraphicsImageRenderer(size: CGSize(width: 32, height: 32)).image { c in
        UIColor.white.withAlphaComponent(0.9).setStroke()
        c.cgContext.setLineWidth(3)
        c.cgContext.strokeEllipse(in: CGRect(x: 3, y: 3, width: 26, height: 26))
    }

    static let sparkleTex: UIImage = UIGraphicsImageRenderer(size: CGSize(width: 128, height: 128)).image { ctx in
        UIColor.black.setFill(); ctx.cgContext.fill(CGRect(x: 0, y: 0, width: 128, height: 128))
        for i in 0..<16 {
            let s = Double(i) * 7.31
            let x = abs(sin(s * 12.9898) * 43758.5453).truncatingRemainder(dividingBy: 1) * 124
            let y = abs(sin(s * 78.233) * 24634.6345).truncatingRemainder(dividingBy: 1) * 124
            UIColor.white.withAlphaComponent(0.55).setFill()
            ctx.cgContext.fillEllipse(in: CGRect(x: x, y: y, width: 4, height: 2))
        }
    }

    static let blobShadow: UIImage = UIGraphicsImageRenderer(size: CGSize(width: 64, height: 64)).image { ctx in
        let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor.black.withAlphaComponent(0.45).cgColor, UIColor.black.withAlphaComponent(0).cgColor] as CFArray, locations: [0, 1])!
        ctx.cgContext.drawRadialGradient(g, startCenter: CGPoint(x: 32, y: 32), startRadius: 0, endCenter: CGPoint(x: 32, y: 32), endRadius: 32, options: [])
    }

    private static var waterCache: [String: UIImage] = [:]
    static func waterTexture(_ base: UIColor) -> UIImage {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        base.getRed(&r, green: &g, blue: &b, alpha: &a)
        let key = "\(Int(r * 255)),\(Int(g * 255)),\(Int(b * 255))"
        if let i = waterCache[key] { return i }
        let s: CGFloat = 128
        let img = UIGraphicsImageRenderer(size: CGSize(width: s, height: s)).image { ctx in
            let c = ctx.cgContext
            // profundidade: mais claro e turquesa em cima, azul fundo embaixo
            let top = WorldPalette.mixc(base, UIColor(hex: 0x6FF0E0), 0.25), bot = WorldPalette.mixc(base, UIColor(hex: 0x0A3A9A), 0.22)
            let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [top.cgColor, base.cgColor, bot.cgColor, top.cgColor] as CFArray, locations: [0, 0.35, 0.7, 1])!
            c.drawLinearGradient(grad, start: .zero, end: CGPoint(x: 0, y: s), options: [])
            let light = WorldPalette.mixc(base, .white, 0.6), dark = WorldPalette.mixc(base, UIColor(hex: 0x0A2A6A), 0.35)
            for (i, col) in [light, dark, light, light].enumerated() {
                col.withAlphaComponent(i == 1 ? 0.35 : 0.5).setStroke()
                c.setLineWidth(i == 1 ? 6 : 2.5)
                let k = CGFloat([2, 1, 3, 2][i]), yoff = CGFloat(i) * 32 + 16, ph = CGFloat(i) * 1.3
                c.beginPath()
                var first = true
                for x in stride(from: CGFloat(0), through: s, by: 4) {
                    let y = yoff + 6 * sin(k * 2 * .pi * x / s + ph)
                    if first { c.move(to: CGPoint(x: x, y: y)); first = false } else { c.addLine(to: CGPoint(x: x, y: y)) }
                }
                c.strokePath()
            }
        }
        waterCache[key] = img
        return img
    }

    static func flow(_ m: SCNMaterial, _ key: String, _ path: String, dx: Float, dy: Float, duration: Double) {
        let a = CABasicAnimation(keyPath: path)
        a.fromValue = NSValue(scnMatrix4: SCNMatrix4Identity)
        a.toValue = NSValue(scnMatrix4: SCNMatrix4MakeTranslation(dx, dy, 0))
        a.duration = duration; a.repeatCount = .infinity
        m.addAnimation(a, forKey: key)
    }

    /// Água animada: textura que flui, brilhos que correm ao contrário, reflexo do céu com Fresnel e brilho especular.
    static func waterMaterial() -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .blinn
        m.specular.contents = UIColor.white
        m.shininess = 0.85
        m.isDoubleSided = true
        m.fresnelExponent = 2.6
        m.diffuse.wrapS = .repeat; m.diffuse.wrapT = .repeat
        m.emission.contents = sparkleTex
        m.emission.wrapS = .repeat; m.emission.wrapT = .repeat
        m.emission.intensity = 0.55
        flow(m, "flowA", "diffuse.contentsTransform", dx: 1, dy: 0.5, duration: 16)
        flow(m, "flowB", "emission.contentsTransform", dx: -1, dy: 1, duration: 9)
        return m
    }

    static func setWater(_ m: SCNMaterial, color: UIColor, sky: UIImage) {
        m.diffuse.contents = waterTexture(color)
        m.reflective.contents = sky
        m.reflective.intensity = 0.5
    }

    // MARK: Geometria
    /// Converte uma malha em SCNGeometry. `uvScale` > 0 gera coordenadas de textura em metros; `shadeHeight` > 0 escurece a base (oclusão falsa).
    static func geometry(_ m: MeshData, uvScale: Float = 0, shadeHeight: Float = 0) -> SCNGeometry {
        var sources = [
            SCNGeometrySource(vertices: m.pos.map { SCNVector3($0.x, $0.y, $0.z) }),
            SCNGeometrySource(normals: m.nor.map { SCNVector3($0.x, $0.y, $0.z) }),
        ]
        if uvScale > 0 {
            sources.append(SCNGeometrySource(textureCoordinates: m.pos.map { CGPoint(x: CGFloat($0.x / uvScale), y: CGFloat($0.z / uvScale)) }))
        }
        if shadeHeight > 0 {
            let cols: [SIMD4<Float>] = m.pos.map { p in
                let k = 0.6 + 0.4 * min(max(p.y / shadeHeight, 0), 1)
                return SIMD4(k, k, k * 1.03, 1)
            }
            let data = cols.withUnsafeBytes { Data($0) }
            sources.append(SCNGeometrySource(data: data, semantic: .color, vectorCount: cols.count, usesFloatComponents: true, componentsPerVector: 4, bytesPerComponent: 4, dataOffset: 0, dataStride: 16))
        }
        return SCNGeometry(sources: sources, elements: [SCNGeometryElement(indices: m.idx, primitiveType: .triangles)])
    }

    // MARK: Partículas
    private static func fadeController() -> SCNParticlePropertyController {
        let a = CAKeyframeAnimation()
        a.values = [0.0, 1.0, 0.0]; a.keyTimes = [0, 0.2, 1]; a.duration = 1
        return SCNParticlePropertyController(animation: a)
    }

    /// Brilhos flutuando continuamente (raridade, marcadores, vaga-lumes).
    static func sparkle(_ c: UIColor, rate: CGFloat = 14, size: CGFloat = 0.12, radius: CGFloat = 1, rise: CGFloat = 0.6) -> SCNParticleSystem {
        let p = SCNParticleSystem()
        p.particleImage = dot
        p.birthRate = rate
        p.particleLifeSpan = 1.8; p.particleLifeSpanVariation = 0.6
        p.emitterShape = SCNSphere(radius: radius)
        p.birthLocation = .volume
        p.particleSize = size; p.particleSizeVariation = size * 0.5
        p.particleColor = c
        p.particleVelocity = rise; p.particleVelocityVariation = rise * 0.6
        p.emittingDirection = SCNVector3(0, 1, 0); p.spreadingAngle = 120
        p.blendMode = .additive
        p.isLightingEnabled = false
        p.propertyControllers = [.opacity: fadeController()]
        return p
    }

    /// Respingo único de água.
    static func splash(_ c: UIColor = UIColor(white: 1, alpha: 0.95), power: CGFloat = 1) -> SCNParticleSystem {
        let p = SCNParticleSystem()
        p.particleImage = dot
        p.loops = false
        p.emissionDuration = 0.12
        p.birthRate = 700
        p.particleLifeSpan = 0.9; p.particleLifeSpanVariation = 0.3
        p.emitterShape = SCNSphere(radius: 0.15)
        p.particleSize = 0.14 * power; p.particleSizeVariation = 0.08
        p.particleColor = c
        p.particleVelocity = 4.5 * power; p.particleVelocityVariation = 1.5
        p.emittingDirection = SCNVector3(0, 1, 0); p.spreadingAngle = 38
        p.acceleration = SCNVector3(0, -9, 0)
        p.blendMode = .alpha
        p.isLightingEnabled = false
        p.propertyControllers = [.opacity: fadeController()]
        return p
    }

    /// Bolhinhas subindo.
    static func bubbles(rate: CGFloat = 3, width: CGFloat = 4) -> SCNParticleSystem {
        let p = SCNParticleSystem()
        p.particleImage = bubble
        p.birthRate = rate
        p.particleLifeSpan = 3.5
        p.emitterShape = SCNPlane(width: width, height: width)
        p.particleSize = 0.2; p.particleSizeVariation = 0.12
        p.particleColor = UIColor(white: 1, alpha: 0.7)
        p.particleVelocity = 0.7; p.particleVelocityVariation = 0.3
        p.emittingDirection = SCNVector3(0, 1, 0); p.spreadingAngle = 10
        p.isLightingEnabled = false
        p.propertyControllers = [.opacity: fadeController()]
        return p
    }

    /// Dispara um respingo avulso e o remove.
    @MainActor
    static func burst(in parent: SCNNode, at pos: SCNVector3, color: UIColor = .white, power: CGFloat = 1) {
        let n = SCNNode(); n.position = pos
        n.addParticleSystem(splash(color, power: power))
        parent.addChildNode(n)
        Task { @MainActor in try? await Task.sleep(for: .seconds(1.6)); n.removeFromParentNode() }
    }

    /// Anel de ondulação que se expande e some, em loop.
    static func ripple(radius: CGFloat = 0.6, grow: CGFloat = 3.2, duration: Double = 1.8, delay: Double = 0, color: UIColor = .white) -> SCNNode {
        let t = SCNTorus(ringRadius: radius, pipeRadius: radius * 0.05)
        let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = color; m.blendMode = .add; m.writesToDepthBuffer = false
        t.materials = [m]
        let n = SCNNode(geometry: t)
        n.opacity = 0
        let cycle = SCNAction.group([
            .sequence([.scale(to: 0.4, duration: 0), .scale(to: grow, duration: duration)]),
            .sequence([.fadeOpacity(to: 0.9, duration: 0), .fadeOut(duration: duration)]),
        ])
        n.runAction(.sequence([.wait(duration: delay), .repeatForever(cycle)]))
        return n
    }

    static func glowMaterial(_ c: UIColor, additive: Bool = false) -> SCNMaterial {
        let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = c
        if additive { m.blendMode = .add; m.writesToDepthBuffer = false }
        return m
    }

    // MARK: Cenário
    static func tree(scale: CGFloat = 1) -> SCNNode {
        let root = SCNNode()
        let trunk = SCNNode(geometry: SCNCylinder(radius: 0.18, height: 1.2))
        trunk.geometry?.materials = [FishBuilder.material(UIColor(hex: 0x7A5636))]
        trunk.position.y = 0.6
        root.addChildNode(trunk)
        for (i, c) in [UIColor(hex: 0x2F9E44), UIColor(hex: 0x4CBF5A)].enumerated() {
            let cone = FishBuilder.inked(SCNCone(topRadius: 0, bottomRadius: i == 0 ? 0.85 : 0.6, height: i == 0 ? 1.4 : 1.1), c, outline: 1.05)
            cone.position.y = i == 0 ? 1.7 : 2.4
            root.addChildNode(cone)
        }
        let tip = FishBuilder.inked(SCNCone(topRadius: 0, bottomRadius: 0.38, height: 0.75), UIColor(hex: 0x6FD06A), outline: 1.06)
        tip.position.y = 3.0
        root.addChildNode(tip)
        for (x, z) in [(-0.5, 0.35), (0.55, 0.2), (0.1, -0.5)] as [(Float, Float)] {
            let bush = FishBuilder.inked(SCNSphere(radius: 0.28), UIColor(hex: 0x4CBF5A), outline: 1.08)
            bush.position = SCNVector3(x, 0.18, z)
            root.addChildNode(bush)
        }
        root.scale = SCNVector3(scale, scale, scale)
        return root
    }

    static func disc(_ img: UIImage, size: CGFloat, y: Float = 0.1) -> SCNNode {
        let p = SCNPlane(width: size, height: size)
        let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = img; m.writesToDepthBuffer = false; m.isDoubleSided = true
        p.materials = [m]
        let n = SCNNode(geometry: p)
        n.eulerAngles.x = -.pi / 2
        n.position.y = y
        n.renderingOrder = 5
        return n
    }
}

#endif
