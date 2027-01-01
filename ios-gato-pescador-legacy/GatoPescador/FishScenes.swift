// LEGACY_DISABLED: original 3D/modern implementation kept for reference. Not compiled in iOS 9 legacy target.
#if false
import SceneKit
import SwiftUI
import UIKit

enum FishBuilder {
    static func material(_ c: UIColor) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .blinn
        m.diffuse.contents = c
        m.specular.contents = UIColor(white: 1, alpha: 1)
        m.shininess = 0.35
        return m
    }

    static func inked(_ g: SCNGeometry, _ color: UIColor, outline: CGFloat = 1.07) -> SCNNode {
        g.materials = [material(color)]
        let n = SCNNode(geometry: g)
        if let o = g.copy() as? SCNGeometry {
            let om = SCNMaterial()
            om.lightingModel = .constant
            om.diffuse.contents = UIColor.black
            om.cullMode = .front
            o.materials = [om]
            let on = SCNNode(geometry: o)
            on.scale = SCNVector3(outline, outline, outline)
            n.addChildNode(on)
        }
        return n
    }

    static func black() -> SCNNode {
        let g = SCNSphere(radius: 0.1)
        g.materials = [{ let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = UIColor.black; return m }()]
        return SCNNode(geometry: g)
    }

    /// Peixe virado para +x, cauda em -x.
    static func build(_ s: FishSpecies, silhouette: Bool = false) -> SCNNode {
        let root = buildBody(s, silhouette: silhouette)
        if !silhouette { decorate(root, s) }
        return root
    }

    /// Identidade por raridade: brilho no material, partículas e aura.
    static func decorate(_ root: SCNNode, _ s: FishSpecies) {
        let col = UIColor(hex: s.look.star ? 0x8FA0FF : s.look.accent)
        if s.rarity != .common {
            let k: CGFloat = [0, 0.12, 0.2, 0.3, 0.25][s.rarity.rawValue]
            root.enumerateHierarchy { n, _ in
                guard let g = n.geometry, g.firstMaterial?.lightingModel == .blinn else { return }
                for m in g.materials { m.emission.contents = WorldPalette.mixc(.black, col, k) }
            }
        }
        switch s.rarity {
        case .epic, .legendary, .special:
            let aura = SCNNode()
            aura.addParticleSystem(FX.sparkle(s.rarity == .special ? UIColor(hex: 0x9FB0FF) : col, rate: s.rarity == .legendary ? 28 : 14, size: 0.09, radius: 0.8, rise: 0.4))
            root.addChildNode(aura)
            if s.rarity == .legendary {
                let halo = SCNNode(geometry: SCNTorus(ringRadius: 0.95, pipeRadius: 0.012))
                halo.geometry?.materials = [FX.glowMaterial(UIColor(hex: 0xFFE680), additive: true)]
                halo.eulerAngles.x = .pi / 2
                halo.runAction(.repeatForever(.rotateBy(x: 0, y: 0, z: 2 * .pi, duration: 5)))
                root.addChildNode(halo)
            }
        default: break
        }
    }

    static func buildBody(_ s: FishSpecies, silhouette: Bool) -> SCNNode {
        if s.look.star { return buildStar(s, silhouette: silhouette) }
        if let model = ModelAssets.fish(s.id) {
            if silhouette { makeSilhouette(model) }
            return model
        }
        if s.id == "melodia" { return buildMelodia(silhouette: silhouette) }
        let p = s.look
        let root = SCNNode()
        let body = UIColor(hex: p.body), fin = UIColor(hex: p.fin), accent = UIColor(hex: p.accent)

        let b = inked(FishArt.body(), body, outline: 1.045)
        b.geometry?.firstMaterial?.diffuse.contents = FishArt.skin(s)
        b.scale = SCNVector3(p.length, p.height, 0.9)
        root.addChildNode(b)

        // olhos
        for sign: CGFloat in [-1, 1] {
            if p.sleepy {
                let cap = SCNCapsule(capRadius: 0.025, height: 0.3)
                cap.materials = [{ let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = UIColor.black; return m }()]
                let n = SCNNode(geometry: cap)
                n.eulerAngles.z = .pi / 2 + 0.15
                n.position = SCNVector3(0.2 * p.length, 0.12, sign * 0.43)
                root.addChildNode(n)
            } else {
                let w = inked(SCNSphere(radius: 0.17), .white)
                w.position = SCNVector3(0.22 * p.length, 0.15 * p.height, sign * 0.36)
                let iris = SCNNode(geometry: SCNSphere(radius: 0.11))
                iris.geometry?.materials = [material(WorldPalette.mixc(fin, .black, 0.15))]
                iris.position = SCNVector3(0.025, 0.012, sign * 0.085)
                w.addChildNode(iris)
                let pupil = black()
                pupil.scale = SCNVector3(0.65, 0.65, 0.65)
                pupil.position = SCNVector3(0.035, 0.018, sign * 0.15)
                w.addChildNode(pupil)
                let hl = SCNNode(geometry: SCNSphere(radius: 0.03))
                hl.geometry?.materials = [{ let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = UIColor.white; return m }()]
                hl.position = SCNVector3(0.055, 0.055, sign * 0.21)
                w.addChildNode(hl)
                root.addChildNode(w)
            }
        }
        // boca
        let mouth = black()
        mouth.scale = SCNVector3(0.7, 1.4, 0.9)
        mouth.position = SCNVector3(0.5 * p.length - 0.02, -0.06, 0)
        root.addChildNode(mouth)

        // bochechas
        for sign: CGFloat in [-1, 1] {
            let cheek = SCNNode(geometry: SCNSphere(radius: 0.06))
            cheek.geometry?.materials = [material(UIColor(hex: 0xFF7D9C))]
            cheek.scale = SCNVector3(1.3, 0.8, 0.3)
            cheek.position = SCNVector3(0.3 * p.length, -0.08 * p.height, sign * 0.355)
            cheek.opacity = 0.75
            root.addChildNode(cheek)
        }

        // cauda
        let pivot = SCNNode()
        pivot.name = "tail"
        pivot.position = SCNVector3(-0.45 * p.length, 0, 0)
        pivot.addChildNode(FishArt.tail(s, color: fin))
        root.addChildNode(pivot)

        // nadadeiras peitorais
        for sign: CGFloat in [-1, 1] {
            let pec = SCNNode()
            pec.name = "pec"
            pec.position = SCNVector3(0.06 * p.length, -0.16 * p.height, sign * 0.43)
            let side = FishArt.pectoral(color: fin)
            side.eulerAngles.z = 0.35
            pec.addChildNode(side)
            pec.eulerAngles.x = Float(sign) * 0.5
            root.addChildNode(pec)
        }

        // nadadeira de baixo (e de cima, para quem não tem enfeite no dorso)
        let under = FishArt.dorsal(color: fin, size: 0.6)
        under.scale = SCNVector3(1, -1, 1)
        under.position = SCNVector3(-0.2 * p.length, -0.42 * p.height, 0)
        root.addChildNode(under)
        if !p.extras.contains(where: { [.dorsal, .crest, .hair, .antenna].contains($0) }) {
            let top = FishArt.dorsal(color: fin, size: 0.85)
            top.name = "dorsal"
            top.position = SCNVector3(-0.06, 0.46 * p.height, 0)
            root.addChildNode(top)
        }

        // perninhas
        if p.legs {
            for x: CGFloat in [-0.14, 0.14] {
                let leg = inked(SCNCylinder(radius: 0.06, height: 0.3), fin)
                leg.position = SCNVector3(x, -0.5 * p.height - 0.05, 0)
                root.addChildNode(leg)
            }
        }

        for e in p.extras {
            switch e {
            case .crest:
                for (i, x) in [CGFloat(-0.12), 0, 0.12].enumerated() {
                    let c = inked(SCNCone(topRadius: 0, bottomRadius: 0.07, height: i == 1 ? 0.3 : 0.22), fin)
                    c.position = SCNVector3(x + 0.05, 0.5 * p.height + 0.08, 0)
                    c.eulerAngles.z = Float(1 - i) * 0.3
                    root.addChildNode(c)
                }
            case .dorsal:
                let d = FishArt.dorsal(color: fin, size: 1.2)
                d.name = "dorsal"
                d.position = SCNVector3(-0.08, 0.46 * p.height, 0)
                root.addChildNode(d)
            case .bow:
                let bowC = UIColor(hex: 0xC8D41A)
                for sgn: CGFloat in [-1, 1] {
                    let c = inked(SCNCone(topRadius: 0, bottomRadius: 0.13, height: 0.28), bowC, outline: 1.1)
                    c.eulerAngles.x = Float(-sgn) * .pi / 2
                    c.position = SCNVector3(0.12, 0.5 * p.height + 0.05, sgn * 0.14)
                    root.addChildNode(c)
                }
                let knot = inked(SCNSphere(radius: 0.07), bowC, outline: 1.1)
                knot.position = SCNVector3(0.12, 0.5 * p.height + 0.05, 0)
                root.addChildNode(knot)
            case .hair:
                let hairC = UIColor(hex: 0xFF8A0A)
                for (i, y) in [CGFloat(0.22), 0.05, -0.12].enumerated() {
                    let c = inked(SCNCone(topRadius: 0, bottomRadius: 0.2, height: 0.9 - CGFloat(i) * 0.12), hairC, outline: 1.06)
                    c.name = "dorsal"
                    c.scale = SCNVector3(1, 1, 0.45)
                    c.eulerAngles.z = .pi / 2 + Float(i - 1) * 0.18
                    c.position = SCNVector3(-0.62, y * p.height, 0)
                    root.addChildNode(c)
                }
                let top = inked(SCNSphere(radius: 0.36), hairC, outline: 1.05)
                top.scale = SCNVector3(1, 0.55, 1)
                top.position = SCNVector3(0.0, 0.5 * p.height - 0.04, 0)
                root.addChildNode(top)
            case .earrings:
                let gold = UIColor(hex: 0xFFD21F)
                for sgn: CGFloat in [-1, 1] {
                    let t = SCNCone(topRadius: 0, bottomRadius: 0.075, height: 0.15)
                    t.radialSegmentCount = 3
                    t.materials = [material(gold)]
                    let n = SCNNode(geometry: t)
                    n.eulerAngles.x = .pi
                    n.position = SCNVector3(0.1, -0.12 * p.height, sgn * 0.5)
                    root.addChildNode(n)
                }
            case .notes:
                let gold = UIColor(hex: 0xE0A82E)
                for (x, sgn) in [(CGFloat(-0.12), CGFloat(1)), (0.0, -1)] {
                    let note = SCNNode()
                    let head = SCNNode(geometry: SCNSphere(radius: 0.05)); head.geometry?.materials = [material(gold)]
                    let stem = SCNNode(geometry: SCNCylinder(radius: 0.014, height: 0.18)); stem.geometry?.materials = [material(gold)]
                    stem.position = SCNVector3(0.045, 0.09, 0)
                    note.addChildNode(head); note.addChildNode(stem)
                    note.position = SCNVector3(x, -0.3 * p.height, sgn * 0.45)
                    root.addChildNode(note)
                }
            case .antenna:
                let stalk = inked(SCNCylinder(radius: 0.045, height: 0.5), body)
                stalk.position = SCNVector3(0.15, 0.5 * p.height + 0.18, 0)
                stalk.eulerAngles.z = -0.35
                root.addChildNode(stalk)
                let bulbG = SCNSphere(radius: 0.15)
                let bulb = inked(bulbG, accent)
                bulb.geometry?.firstMaterial?.emission.contents = accent
                bulb.position = SCNVector3(0.32, 0.5 * p.height + 0.46, 0)
                root.addChildNode(bulb)
            case .spots:
                break // as pintas são pintadas na pele
            }
        }

        if silhouette { makeSilhouette(root) }
        return root
    }

    static func starPath(outer: CGFloat, inner: CGFloat) -> UIBezierPath {
        let path = UIBezierPath()
        for i in 0..<10 {
            let a = .pi / 2 + CGFloat(i) * .pi / 5
            let r = i % 2 == 0 ? outer : inner
            let pt = CGPoint(x: cos(a) * r, y: sin(a) * r)
            if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
        }
        path.close()
        return path
    }

    static func stroke(_ path: UIBezierPath, width: CGFloat, depth: CGFloat = 0.02) -> SCNNode {
        let outline = UIBezierPath(cgPath: path.cgPath.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 1))
        let g = SCNShape(path: outline, extrusionDepth: depth)
        g.materials = [{ let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = UIColor.black; return m }()]
        return SCNNode(geometry: g)
    }

    /// Peixe Estrela: estrela azul extrudada com rostinho feliz e rabo em gota, fiel ao desenho.
    static func buildStar(_ s: FishSpecies, silhouette: Bool) -> SCNNode {
        let root = SCNNode()
        let blue = UIColor(hex: s.look.body)
        let shape = SCNShape(path: starPath(outer: 0.66, inner: 0.30), extrusionDepth: 0.34)
        shape.chamferRadius = 0.06
        let body = inked(shape, blue, outline: 1.05)
        let bb = shape.boundingBox
        body.pivot = SCNMatrix4MakeTranslation(0, 0, (bb.min.z + bb.max.z) / 2)
        let half = CGFloat(bb.max.z - bb.min.z) / 2 + 0.012
        let holder = SCNNode()
        holder.name = "body"
        holder.addChildNode(body)

        for side: CGFloat in [1, -1] {
            let face = SCNNode()
            face.position = SCNVector3(0, 0.02, side * half)
            if side < 0 { face.eulerAngles.y = .pi }
            for ex: CGFloat in [-0.17, 0.17] {
                let arc = UIBezierPath(arcCenter: CGPoint(x: ex, y: 0.02), radius: 0.07, startAngle: .pi * 0.1, endAngle: .pi * 0.9, clockwise: true)
                face.addChildNode(stroke(arc, width: 0.028))
            }
            let smile = UIBezierPath()
            smile.move(to: CGPoint(x: -0.06, y: -0.12))
            smile.addLine(to: CGPoint(x: -0.06, y: -0.17))
            smile.addQuadCurve(to: CGPoint(x: 0.06, y: -0.17), controlPoint: CGPoint(x: 0, y: -0.27))
            smile.addLine(to: CGPoint(x: 0.06, y: -0.12))
            face.addChildNode(stroke(smile, width: 0.028))
            for (x, y, r) in [(0.0, 0.38, 0.035), (-0.32, 0.1, 0.022), (0.3, 0.12, 0.028), (-0.2, -0.28, 0.03), (0.22, -0.27, 0.022)] as [(Float, Float, CGFloat)] {
                let dot = SCNNode(geometry: SCNSphere(radius: r))
                dot.geometry?.materials = [FX.glowMaterial(UIColor(hex: 0xBFD0FF))]
                dot.position = SCNVector3(x, y, 0)
                dot.scale = SCNVector3(1, 1, 0.3)
                face.addChildNode(dot)
            }
            for x: Float in [-0.25, 0.25] {
                let cheek = SCNNode(geometry: SCNSphere(radius: 0.055))
                cheek.geometry?.materials = [FX.glowMaterial(UIColor(hex: 0xFF8FB0))]
                cheek.position = SCNVector3(x, -0.12, 0)
                cheek.scale = SCNVector3(1.3, 0.8, 0.25)
                face.addChildNode(cheek)
            }
            holder.addChildNode(face)
        }
        root.addChildNode(holder)

        // rabo em gota
        let pivot = SCNNode(); pivot.name = "tail"
        pivot.position = SCNVector3(-0.5, -0.2, 0)
        let t = UIBezierPath()
        t.move(to: CGPoint(x: 0, y: 0.02))
        t.addCurve(to: CGPoint(x: -0.62, y: 0.2), controlPoint1: CGPoint(x: -0.2, y: 0.12), controlPoint2: CGPoint(x: -0.45, y: 0.22))
        t.addCurve(to: CGPoint(x: -0.4, y: -0.42), controlPoint1: CGPoint(x: -0.7, y: -0.08), controlPoint2: CGPoint(x: -0.6, y: -0.36))
        t.addCurve(to: CGPoint(x: 0, y: 0.02), controlPoint1: CGPoint(x: -0.25, y: -0.45), controlPoint2: CGPoint(x: -0.05, y: -0.2))
        t.close()
        let tg = SCNShape(path: t, extrusionDepth: 0.08)
        tg.chamferRadius = 0.02
        let tail = inked(tg, blue, outline: 1.07)
        let tb = tg.boundingBox
        tail.pivot = SCNMatrix4MakeTranslation(0, 0, (tb.min.z + tb.max.z) / 2)
        pivot.addChildNode(tail)
        root.addChildNode(pivot)

        if silhouette { makeSilhouette(root) }
        return root
    }

    static func makeSilhouette(_ n: SCNNode) {
        n.enumerateHierarchy { node, _ in
            for m in node.geometry?.materials ?? [] {
                m.lightingModel = .constant
                m.diffuse.contents = UIColor(hex: 0x3A3340)
                m.emission.contents = UIColor.black
            }
        }
    }

    static func wiggle(_ root: SCNNode, speed: Double = 0.3) {
        func ease(_ a: SCNAction) -> SCNAction { a.timingMode = .easeInEaseOut; return a }
        root.enumerateChildNodes { n, _ in
            if n.name == "pec" {
                let base = n.eulerAngles.x
                n.runAction(.repeatForever(.sequence([ease(.rotateTo(x: CGFloat(base) * 0.3, y: 0, z: 0, duration: speed * 1.4)), ease(.rotateTo(x: CGFloat(base) * 1.4, y: 0, z: 0, duration: speed * 1.4))])))
            } else if n.name == "dorsal" {
                n.runAction(.repeatForever(.sequence([ease(.rotateBy(x: 0, y: 0, z: 0.12, duration: speed * 2)), ease(.rotateBy(x: 0, y: 0, z: -0.12, duration: speed * 2))])))
            } else if n.name == "hair" {
                let b = n.eulerAngles.z
                n.runAction(.repeatForever(.sequence([ease(.rotateTo(x: 0, y: 0.22, z: CGFloat(b) + 0.08, duration: speed * 2.2)), ease(.rotateTo(x: 0, y: -0.22, z: CGFloat(b) - 0.06, duration: speed * 2.2))])))
            } else if n.name == "body" {
                n.runAction(.repeatForever(.sequence([ease(.rotateTo(x: 0, y: 0, z: 0.14, duration: speed * 3)), ease(.rotateTo(x: 0, y: 0, z: -0.14, duration: speed * 3))])))
            }
        }
        // balanço do corpo: leve rolagem e guinada, como nado de verdade
        root.runAction(.repeatForever(.sequence([
            ease(.rotateTo(x: 0.07, y: 0.05, z: 0.03, duration: speed * 3)),
            ease(.rotateTo(x: -0.07, y: -0.05, z: -0.03, duration: speed * 3)),
        ])))
        root.childNode(withName: "tail", recursively: false)?.runAction(.repeatForever(.sequence([
            .rotateTo(x: 0, y: 0.5, z: 0, duration: speed, usesShortestUnitArc: true),
            .rotateTo(x: 0, y: -0.5, z: 0, duration: speed, usesShortestUnitArc: true),
        ])))
    }
}

enum FishScenes {
    static func addLights(_ scene: SCNScene) {
        let amb = SCNNode(); amb.light = SCNLight(); amb.light?.type = .ambient; amb.light?.intensity = 750
        amb.light?.color = UIColor(white: 1, alpha: 1)
        scene.rootNode.addChildNode(amb)
        let dir = SCNNode(); dir.light = SCNLight(); dir.light?.type = .directional; dir.light?.intensity = 800
        dir.eulerAngles = SCNVector3(-0.7, -0.5, 0)
        scene.rootNode.addChildNode(dir)
    }

    static func camera(z: Float, fov: CGFloat = 40) -> SCNNode {
        let cam = SCNNode(); cam.camera = SCNCamera(); cam.camera?.fieldOfView = fov
        cam.position = SCNVector3(0, 0.1, z)
        return cam
    }

    static func display(_ s: FishSpecies) -> SCNScene {
        let scene = SCNScene()
        scene.background.contents = UIColor.clear
        addLights(scene)
        scene.rootNode.addChildNode(camera(z: 3.8))
        let holder = SCNNode()
        holder.eulerAngles.y = -0.5
        let fish = FishBuilder.build(s)
        let entry = SCNNode()
        entry.addChildNode(fish)
        holder.addChildNode(entry)
        entry.position = SCNVector3(0, -2.6, 0)
        entry.scale = SCNVector3(0.3, 0.3, 0.3)
        let rise = SCNAction.group([
            { let a = SCNAction.move(to: SCNVector3(0, 0, 0), duration: 0.75); a.timingMode = .easeOut; return a }(),
            { let a = SCNAction.scale(to: 1, duration: 0.75); a.timingMode = .easeOut; return a }(),
            { let a = SCNAction.rotateBy(x: 0, y: 0, z: -2 * .pi, duration: 0.75); a.timingMode = .easeOut; return a }(),
        ])
        entry.runAction(rise)
        let sc = scene
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.55))
            FX.burst(in: sc.rootNode, at: SCNVector3(0, -0.6, 0), color: UIColor(hex: s.rarity == .common ? 0xBFE9FF : 0xFFF2A0), power: 1.2)
        }
        FishBuilder.wiggle(fish)
        holder.runAction(.repeatForever(.sequence([
            { let a = SCNAction.rotateTo(x: 0, y: -1.0, z: 0, duration: 2.4, usesShortestUnitArc: true); a.timingMode = .easeInEaseOut; return a }(),
            { let a = SCNAction.rotateTo(x: 0, y: -0.1, z: 0, duration: 2.4, usesShortestUnitArc: true); a.timingMode = .easeInEaseOut; return a }(),
        ])))
        let bob = SCNAction.sequence([.moveBy(x: 0, y: 0.1, z: 0, duration: 1.1), .moveBy(x: 0, y: -0.1, z: 0, duration: 1.1)])
        bob.timingMode = .easeInEaseOut
        scene.rootNode.addChildNode(holder)
        holder.runAction(.repeatForever(bob))
        return scene
    }

    static func aquarium(_ fish: [FishSpecies]) -> SCNScene {
        let scene = SCNScene()
        let size = CGSize(width: 8, height: 256)
        let img = UIGraphicsImageRenderer(size: size).image { ctx in
            let cs = CGColorSpaceCreateDeviceRGB()
            let g = CGGradient(colorsSpace: cs, colors: [UIColor(hex: 0x7BE3F2).cgColor, UIColor(hex: 0x1C9BC7).cgColor] as CFArray, locations: [0, 1])!
            ctx.cgContext.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
        }
        scene.background.contents = img
        addLights(scene)
        scene.rootNode.addChildNode(camera(z: 7.5))

        let sand = SCNNode(geometry: SCNBox(width: 9, height: 0.6, length: 4, chamferRadius: 0.2))
        sand.geometry?.materials = [FishBuilder.material(UIColor(hex: 0xF2D9A0))]
        sand.position = SCNVector3(0, -2.2, -0.5)
        scene.rootNode.addChildNode(sand)

        for (i, x) in [CGFloat(-2.8), -2.2, 2.4, 3.0, 0.2].enumerated() {
            let h: CGFloat = i == 4 ? 0.9 : 1.4
            let pl = SCNNode(geometry: SCNCapsule(capRadius: 0.1, height: h))
            pl.geometry?.materials = [FishBuilder.material(UIColor(hex: i % 2 == 0 ? 0x2F9E44 : 0x7ED957))]
            pl.pivot = SCNMatrix4MakeTranslation(0, -Float(h) / 2, 0)
            pl.position = SCNVector3(x, -1.95, -0.8 - CGFloat(i % 2) * 0.4)
            pl.runAction(.repeatForever(.sequence([.rotateTo(x: 0, y: 0, z: 0.15, duration: 1.8 + Double(i) * 0.2), .rotateTo(x: 0, y: 0, z: -0.15, duration: 1.8 + Double(i) * 0.2)])))
            scene.rootNode.addChildNode(pl)
        }

        let ps = SCNParticleSystem()
        ps.birthRate = 3
        ps.particleLifeSpan = 5
        ps.particleVelocity = 0.8
        ps.particleVelocityVariation = 0.3
        ps.emitterShape = SCNPlane(width: 6, height: 0.1)
        ps.particleSize = 0.09
        ps.particleColor = UIColor(white: 1, alpha: 0.6)
        ps.emittingDirection = SCNVector3(0, 1, 0)
        ps.spreadingAngle = 8
        ps.particleImage = UIGraphicsImageRenderer(size: CGSize(width: 32, height: 32)).image { c in
            UIColor.white.setStroke()
            c.cgContext.setLineWidth(3)
            c.cgContext.strokeEllipse(in: CGRect(x: 3, y: 3, width: 26, height: 26))
        }
        let pn = SCNNode(); pn.position = SCNVector3(0, -1.8, 0.5)
        pn.addParticleSystem(ps)
        scene.rootNode.addChildNode(pn)

        for (i, s) in fish.enumerated() {
            let container = SCNNode()
            let inner = SCNNode()
            let f = FishBuilder.build(s)
            f.scale = SCNVector3(0.55, 0.55, 0.55)
            inner.addChildNode(f)
            FishBuilder.wiggle(f, speed: 0.25 + Double(i % 3) * 0.05)
            let bob = SCNAction.sequence([.moveBy(x: 0, y: 0.12, z: 0, duration: 1.0), .moveBy(x: 0, y: -0.12, z: 0, duration: 1.0)])
            bob.timingMode = .easeInEaseOut
            inner.runAction(.repeatForever(bob))
            container.addChildNode(inner)
            let range: CGFloat = 2.4
            let y = CGFloat.random(in: -1.1...1.1)
            let z = CGFloat.random(in: -1.0...1.0)
            container.position = SCNVector3(CGFloat.random(in: -range...range), y, z)
            let dur = Double.random(in: 7...11)
            // Metade nada para cada lado e o primeiro trecho mantém a velocidade, para o cardume não se amontoar.
            let dir: CGFloat = i % 2 == 0 ? 1 : -1
            if dir < 0 { container.eulerAngles.y = .pi }
            let first = dur * Double(abs(dir * range - CGFloat(container.position.x)) / (2 * range))
            let turn = SCNAction.rotateBy(x: 0, y: .pi, z: 0, duration: 0.6)
            container.runAction(.sequence([
                .move(to: SCNVector3(dir * range, y, z), duration: first),
                turn,
                .repeatForever(.sequence([
                    .move(to: SCNVector3(-dir * range, y, z), duration: dur), turn,
                    .move(to: SCNVector3(dir * range, y, z), duration: dur), turn,
                ])),
            ]))
            scene.rootNode.addChildNode(container)
        }
        return scene
    }
}

@MainActor
enum FishImages {
    private static var cache: [String: UIImage] = [:]
    private static let renderer = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)

    static func image(_ s: FishSpecies, silhouette: Bool) -> UIImage? {
        let key = s.id + (silhouette ? "_s" : "")
        if let i = cache[key] { return i }
        let scene = SCNScene()
        scene.background.contents = UIColor(hex: 0xFFEBC8)
        FishScenes.addLights(scene)
        let cam = FishScenes.camera(z: 3.8)
        scene.rootNode.addChildNode(cam)
        let fish = FishBuilder.build(s, silhouette: silhouette)
        fish.eulerAngles.y = -0.6
        scene.rootNode.addChildNode(fish)
        renderer.scene = scene
        renderer.pointOfView = cam
        let img = renderer.snapshot(atTime: 0, with: CGSize(width: 240, height: 240), antialiasingMode: .multisampling4X)
        cache[key] = img
        return img
    }
}

struct FishSceneView: UIViewRepresentable {
    let scene: SCNScene
    func makeUIView(context: Context) -> SCNView {
        let v = SCNView()
        v.scene = scene
        v.backgroundColor = .clear
        v.antialiasingMode = .multisampling4X
        v.rendersContinuously = true
        v.isUserInteractionEnabled = false
        return v
    }
    func updateUIView(_ uiView: SCNView, context: Context) {}
}

#endif
