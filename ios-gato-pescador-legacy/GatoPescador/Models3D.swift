// LEGACY_DISABLED: original 3D/modern implementation kept for reference. Not compiled in iOS 9 legacy target.
#if false
import SceneKit
import UIKit

enum PlayerModel {
    /// Gato Pescador em 3D, olhando para +z.
    static func build() -> SCNNode {
        ModelAssets.cat() ?? buildDrawn()
    }

    private static func buildDrawn() -> SCNNode {
        let root = SCNNode()
        let blue = UIColor(hex: 0x00A8F0), red = UIColor(hex: 0xED1C24), gray = UIColor(hex: 0x666666)
        let body = SCNNode(); body.name = "body"
        root.addChildNode(body)

        let headG = SCNSphere(radius: 0.8); headG.segmentCount = 40
        let head = FishBuilder.inked(headG, blue, outline: 1.05)
        head.scale = SCNVector3(1.05, 0.95, 0.92)
        head.position = SCNVector3(0, 2.55, 0)
        body.addChildNode(head)
        for s: CGFloat in [-1, 1] {
            let ear = FishBuilder.inked(SCNCone(topRadius: 0, bottomRadius: 0.36, height: 0.85), blue, outline: 1.08)
            ear.position = SCNVector3(s * 0.52, 3.25, 0)
            ear.eulerAngles.z = Float(-s) * 0.4
            ear.scale = SCNVector3(1, 1, 0.5)
            body.addChildNode(ear)
            let eye = FishBuilder.inked(SCNSphere(radius: 0.3), .white, outline: 1.1)
            eye.position = SCNVector3(s * 0.33, 2.7, 0.62)
            let pupil = FishBuilder.black()
            pupil.scale = SCNVector3(1.3, 1.3, 1.3)
            pupil.position = SCNVector3(s * 0.02, 0.06, 0.24)
            eye.addChildNode(pupil)
            body.addChildNode(eye)
        }
        let nose = SCNNode(geometry: SCNSphere(radius: 0.09))
        nose.geometry?.materials = [FishBuilder.material(UIColor(hex: 0xFF9EB5))]
        nose.position = SCNVector3(0, 2.36, 0.78)
        body.addChildNode(nose)

        let torso = FishBuilder.inked(SCNBox(width: 0.8, height: 0.95, length: 0.55, chamferRadius: 0.12), red, outline: 1.06)
        torso.position = SCNVector3(0, 1.3, 0)
        body.addChildNode(torso)
        let shorts = FishBuilder.inked(SCNBox(width: 0.82, height: 0.38, length: 0.57, chamferRadius: 0.08), gray, outline: 1.06)
        shorts.position = SCNVector3(0, 0.72, 0)
        body.addChildNode(shorts)

        let tail = FishBuilder.inked(SCNCapsule(capRadius: 0.14, height: 1.0), blue, outline: 1.1)
        tail.position = SCNVector3(0.1, 1.1, -0.5)
        tail.eulerAngles = SCNVector3(-1.0, 0, 0.5)
        body.addChildNode(tail)
        tail.runAction(.repeatForever(.sequence([.rotateBy(x: 0, y: 0, z: 0.35, duration: 0.7), .rotateBy(x: 0, y: 0, z: -0.35, duration: 0.7)])))

        for (i, x) in [CGFloat(-0.2), 0.2].enumerated() {
            let hip = SCNNode(); hip.name = i == 0 ? "legL" : "legR"
            hip.position = SCNVector3(x, 0.55, 0)
            let leg = FishBuilder.inked(SCNCylinder(radius: 0.13, height: 0.5), .black, outline: 1.0)
            leg.position = SCNVector3(0, -0.25, 0)
            let foot = FishBuilder.inked(SCNSphere(radius: 0.2), .black, outline: 1.0)
            foot.scale = SCNVector3(1, 0.6, 1.6)
            foot.position = SCNVector3(0, -0.5, 0.12)
            hip.addChildNode(leg); hip.addChildNode(foot)
            body.addChildNode(hip)
        }
        body.runAction(.repeatForever(.sequence([.moveBy(x: 0, y: 0.08, z: 0, duration: 0.9), .moveBy(x: 0, y: -0.08, z: 0, duration: 0.9)])), forKey: "idle")
        return root
    }

    static func setWalking(_ root: SCNNode, _ walking: Bool) {
        // O modelo 3D não tem animação de andar: dá passinhos com um balanço.
        if let model = root.childNode(withName: "catModel", recursively: false) {
            if !walking {
                model.removeAction(forKey: "walk")
                model.runAction(.group([.move(to: SCNVector3Zero, duration: 0.15), .rotateTo(x: 0, y: 0, z: 0, duration: 0.15)]))
            } else if model.action(forKey: "walk") == nil {
                let step = { (side: CGFloat) -> SCNAction in
                    .sequence([
                        .group([.moveBy(x: 0, y: 0.18, z: 0, duration: 0.14), .rotateTo(x: 0.08, y: 0, z: 0.08 * side, duration: 0.14)]),
                        .moveBy(x: 0, y: -0.18, z: 0, duration: 0.14),
                    ])
                }
                model.runAction(.repeatForever(.sequence([step(1), step(-1)])), forKey: "walk")
            }
            return
        }
        for (name, sign) in [("legL", 1.0), ("legR", -1.0)] {
            guard let leg = root.childNode(withName: name, recursively: true) else { continue }
            if walking {
                if leg.action(forKey: "walk") == nil {
                    leg.runAction(.repeatForever(.sequence([
                        .rotateTo(x: CGFloat(0.7 * sign), y: 0, z: 0, duration: 0.25),
                        .rotateTo(x: CGFloat(-0.7 * sign), y: 0, z: 0, duration: 0.25)])), forKey: "walk")
                }
            } else {
                leg.removeAction(forKey: "walk")
                leg.runAction(.rotateTo(x: 0, y: 0, z: 0, duration: 0.15))
            }
        }
    }
}

enum LakeLandmark {
    static func build(_ lake: Lake, reachable: Bool) -> SCNNode {
        let root = SCNNode()
        root.name = "lake:\(lake.id)"
        let accent = reachable ? UIColor(hex: 0x13A4F0) : UIColor(hex: 0x9AA0B5)
        let glowC = reachable ? UIColor(hex: 0x7FE3FF) : UIColor(hex: 0xB9BED0)

        // praia + água rasa + água com ondas: um pedacinho de lago de verdade
        let sandG = SCNCylinder(radius: 9.2, height: 0.12)
        sandG.materials = [FishBuilder.material(UIColor(hex: 0xEBD9A4))]
        let sand = SCNNode(geometry: sandG); sand.position.y = 0.06; root.addChildNode(sand)
        let pond = SCNCylinder(radius: 7.6, height: 0.2)
        let pm = FX.waterMaterial(); FX.setWater(pm, color: reachable ? UIColor(hex: 0x3FC6E8) : UIColor(hex: 0x7FA6C0), sky: WorldPalette.skyImage(.afternoon, .clear))
        pond.materials = [pm]
        let water = SCNNode(geometry: pond); water.position.y = 0.14; root.addChildNode(water)
        let foam = SCNNode(geometry: SCNTorus(ringRadius: 7.6, pipeRadius: 0.14))
        foam.geometry?.materials = [FX.glowMaterial(UIColor(white: 1, alpha: 0.85))]
        foam.position.y = 0.26
        foam.runAction(.repeatForever(.sequence([.fadeOpacity(to: 0.4, duration: 1.3), .fadeOpacity(to: 1, duration: 1.3)])))
        root.addChildNode(foam)
        for i in 0..<3 {
            let r = FX.ripple(radius: 1.2, grow: 5.2, duration: 3.2, delay: Double(i) * 1.07, color: glowC)
            r.position.y = 0.3
            root.addChildNode(r)
        }

        // docas de madeira
        let wood = UIColor(hex: 0x9A6A3A), woodDark = UIColor(hex: 0x6E4726)
        for i in 0..<5 {
            let plank = FishBuilder.inked(SCNBox(width: 1.1, height: 0.18, length: 5.6, chamferRadius: 0.03), i % 2 == 0 ? wood : UIColor(hex: 0xB07C48), outline: 1.03)
            plank.position = SCNVector3(-2.4 + Float(i) * 1.2, 0.62, 3.6)
            root.addChildNode(plank)
        }
        for (x, z) in [(-2.9, 1.0), (2.9, 1.0), (-2.9, 6.1), (2.9, 6.1)] as [(Float, Float)] {
            let post = FishBuilder.inked(SCNCylinder(radius: 0.22, height: 1.6), woodDark, outline: 1.06)
            post.position = SCNVector3(x, 0.8, z)
            root.addChildNode(post)
        }
        // lanterna emissiva (brilha com o bloom)
        let pole = FishBuilder.inked(SCNCylinder(radius: 0.1, height: 2.6), woodDark, outline: 1.08)
        pole.position = SCNVector3(2.9, 1.9, 1.0)
        root.addChildNode(pole)
        let lamp = SCNNode(geometry: SCNSphere(radius: 0.3))
        let lm = FX.glowMaterial(reachable ? UIColor(hex: 0xFFE9A0) : UIColor(hex: 0xC8C8D0))
        lm.emission.contents = reachable ? UIColor(hex: 0xFFD560) : UIColor.gray
        lamp.geometry?.materials = [lm]
        lamp.position = SCNVector3(2.9, 3.3, 1.0)
        lamp.runAction(.repeatForever(.sequence([.scale(to: 1.15, duration: 0.9), .scale(to: 0.95, duration: 0.9)])))
        root.addChildNode(lamp)
        // boias flutuando
        for (x, z, c) in [(-4.5, -2.0, 0xED1C24), (4.2, -3.0, 0xFFF000)] as [(Float, Float, UInt)] {
            let b = FishBuilder.inked(SCNSphere(radius: 0.35), UIColor(hex: c), outline: 1.08)
            b.position = SCNVector3(x, 0.35, z)
            b.runAction(.repeatForever(.sequence([.moveBy(x: 0, y: 0.18, z: 0, duration: 1.1), .moveBy(x: 0, y: -0.18, z: 0, duration: 1.1)])))
            root.addChildNode(b)
        }
        // árvores em volta
        for (x, z, k) in [(-8.5, -4.0, 1.4), (8.8, -2.0, 1.2), (-7.0, 5.5, 1.0), (7.5, 6.5, 1.3)] as [(Float, Float, CGFloat)] {
            let t = FX.tree(scale: k * 1.6); t.position = SCNVector3(x, 0, z); root.addChildNode(t)
        }

        // marcador flutuante: peixe girando + anéis + halo
        let ring = SCNTorus(ringRadius: 3.2, pipeRadius: 0.2)
        let rm = FX.glowMaterial(accent); rm.emission.contents = accent
        ring.materials = [rm]
        let ringN = SCNNode(geometry: ring); ringN.position = SCNVector3(0, 7.5, 0); ringN.eulerAngles.x = .pi / 2
        let ringH = SCNNode(); ringH.addChildNode(ringN)
        ringH.runAction(.repeatForever(.rotateBy(x: 0, y: 3, z: 0, duration: 4)))
        root.addChildNode(ringH)
        let ring2 = SCNNode(geometry: SCNTorus(ringRadius: 2.3, pipeRadius: 0.12))
        ring2.geometry?.materials = [FX.glowMaterial(glowC, additive: true)]
        ring2.position = SCNVector3(0, 7.5, 0)
        ring2.runAction(.repeatForever(.rotateBy(x: 4, y: 2, z: 0, duration: 5)))
        root.addChildNode(ring2)

        let halo = FX.disc(FX.dot, size: 9, y: 0)
        halo.geometry?.firstMaterial?.blendMode = .add
        halo.geometry?.firstMaterial?.diffuse.contents = glowC.withAlphaComponent(0.55)
        let billboard = SCNBillboardConstraint(); billboard.freeAxes = .all
        let haloH = SCNNode(); haloH.position = SCNVector3(0, 7.5, 0)
        halo.eulerAngles = SCNVector3Zero; halo.position = SCNVector3Zero
        haloH.addChildNode(halo); haloH.constraints = [billboard]
        root.addChildNode(haloH)

        let seed = lake.id.utf8.reduce(0) { ($0 &* 31) &+ Int($1) }
        let species = FishSpecies.all[abs(seed) % FishSpecies.all.count]
        let fish = FishBuilder.build(species)
        fish.scale = SCNVector3(2.4, 2.4, 2.4)
        // LOD: de longe, a malha da barriga é simplificada
        fish.enumerateHierarchy { n, _ in
            if let sph = n.geometry as? SCNSphere, let low = sph.copy() as? SCNSphere {
                low.segmentCount = 10
                sph.levelsOfDetail = [SCNLevelOfDetail(geometry: low, worldSpaceDistance: 70)]
            }
        }
        FishBuilder.wiggle(fish)
        let holder = SCNNode()
        holder.position = SCNVector3(0, 7.5, 0)
        holder.addChildNode(fish)
        holder.runAction(.repeatForever(.rotateBy(x: 0, y: 2, z: 0, duration: 4)))
        holder.runAction(.repeatForever(.sequence([.moveBy(x: 0, y: 0.6, z: 0, duration: 1.2), .moveBy(x: 0, y: -0.6, z: 0, duration: 1.2)])))
        root.addChildNode(holder)

        if reachable {
            let sp = SCNNode(); sp.position = SCNVector3(0, 7.5, 0)
            sp.addParticleSystem(FX.sparkle(UIColor(hex: 0xBFF1FF), rate: 16, size: 0.35, radius: 3.4, rise: 1.2))
            root.addChildNode(sp)
            let bub = SCNNode(); bub.position = SCNVector3(0, 0.3, 0)
            bub.addParticleSystem(FX.bubbles(rate: 2.5, width: 9))
            root.addChildNode(bub)
        }

        let beamG = SCNCylinder(radius: 0.9, height: 260)
        let bm = SCNMaterial(); bm.lightingModel = .constant
        bm.diffuse.contents = accent.withAlphaComponent(0.22)
        bm.blendMode = .add; bm.writesToDepthBuffer = false
        beamG.materials = [bm]
        let beam = SCNNode(geometry: beamG)
        beam.position = SCNVector3(0, 135, 0)
        beam.renderingOrder = 20
        root.addChildNode(beam)

        let hitG = SCNCylinder(radius: 10, height: 30)
        let hm = SCNMaterial(); hm.diffuse.contents = UIColor.clear; hm.transparency = 0.01
        hitG.materials = [hm]
        let hit = SCNNode(geometry: hitG); hit.position = SCNVector3(0, 15, 0)
        root.addChildNode(hit)
        return root
    }
}

extension FishScenes {
    static func lake(period: TimeOfDay, fishing: Bool) -> SCNScene {
        let scene = SCNScene()
        let pal = WorldPalette.make(period, .clear)
        let sky = WorldPalette.skyImage(period, .clear)
        scene.background.contents = sky
        scene.fogColor = pal.fog; scene.fogStartDistance = 22; scene.fogEndDistance = 90
        let amb = SCNNode(); amb.light = SCNLight(); amb.light?.type = .ambient; amb.light?.intensity = pal.ambientI; amb.light?.color = pal.ambient
        let sun = SCNNode(); sun.light = SCNLight(); sun.light?.type = .directional; sun.light?.intensity = pal.sunI; sun.light?.color = pal.sun
        sun.eulerAngles = SCNVector3(-0.8, 0.6, 0)
        if GFX.high && period != .night {
            sun.light?.castsShadow = true; sun.light?.shadowRadius = 3; sun.light?.shadowColor = UIColor(white: 0, alpha: 0.35)
            sun.light?.shadowMapSize = CGSize(width: 1024, height: 1024)
        }
        scene.rootNode.addChildNode(amb); scene.rootNode.addChildNode(sun)

        let cam = SCNNode(); cam.camera = SCNCamera(); cam.camera?.fieldOfView = 50
        cam.camera?.zFar = 200
        if GFX.high { cam.camera?.wantsHDR = true; cam.camera?.bloomIntensity = 0.5; cam.camera?.bloomThreshold = 0.92; cam.camera?.vignettingIntensity = 0.3 }
        cam.position = SCNVector3(0.5, 3.6, 10)
        cam.eulerAngles.x = -0.22
        scene.rootNode.addChildNode(cam)
        // respiração suave da câmera; na pescaria, aproxima um pouco
        let drift = SCNAction.sequence([.moveBy(x: 0.25, y: 0.1, z: 0, duration: 3), .moveBy(x: -0.25, y: -0.1, z: 0, duration: 3)])
        drift.timingMode = .easeInEaseOut
        cam.runAction(.repeatForever(drift))
        if fishing { let z = SCNAction.move(by: SCNVector3(0.4, -0.2, -1.4), duration: 1.8); z.timingMode = .easeInEaseOut; cam.runAction(z) }

        // água com ondas (malha com UV) e reflexo do céu
        var wm = MeshData()
        let ext: Float = 70
        wm.quad(SIMD3(-ext, 0, ext), SIMD3(ext, 0, ext), SIMD3(ext, 0, -ext), SIMD3(-ext, 0, -ext), SIMD3(0, 1, 0))
        let wg = FX.geometry(wm, uvScale: 9)
        let wmat = FX.waterMaterial(); FX.setWater(wmat, color: pal.water, sky: sky)
        wg.materials = [wmat]
        scene.rootNode.addChildNode(SCNNode(geometry: wg))

        // morros distantes
        for (x, z, r, c) in [(-30.0, -45.0, 18.0, 0x7FB58A), (8.0, -55.0, 26.0, 0x6FA58A), (38.0, -42.0, 16.0, 0x86BB8E)] as [(CGFloat, CGFloat, CGFloat, UInt)] {
            let hill = SCNNode(geometry: SCNSphere(radius: r))
            hill.geometry?.materials = [FishBuilder.material(WorldPalette.mixc(UIColor(hex: c), pal.fog, period == .night ? 0.6 : 0.35))]
            hill.position = SCNVector3(x, -r * 0.55, z)
            scene.rootNode.addChildNode(hill)
        }

        let bank = FishBuilder.inked(SCNBox(width: 5, height: 0.8, length: 4, chamferRadius: 0.3), UIColor(hex: 0x7ED957))
        bank.position = SCNVector3(-4.2, 0.2, 0)
        scene.rootNode.addChildNode(bank)
        let sandBank = SCNNode(geometry: SCNCylinder(radius: 4.6, height: 0.1))
        sandBank.geometry?.materials = [FishBuilder.material(UIColor(hex: 0xEBD9A4))]
        sandBank.position = SCNVector3(-5.6, 0.05, 0); sandBank.scale = SCNVector3(1, 1, 1.2)
        scene.rootNode.addChildNode(sandBank)
        let shoreFoam = SCNNode(geometry: SCNTorus(ringRadius: 4.9, pipeRadius: 0.07))
        shoreFoam.geometry?.materials = [FX.glowMaterial(UIColor(white: 1, alpha: 0.8))]
        shoreFoam.position = SCNVector3(-5.6, 0.12, 0); shoreFoam.scale = SCNVector3(1, 1, 1.2)
        shoreFoam.runAction(.repeatForever(.sequence([.fadeOpacity(to: 0.3, duration: 1.2), .fadeOpacity(to: 1, duration: 1.2)])))
        scene.rootNode.addChildNode(shoreFoam)
        for (x, z, k) in [(-6.5, -2.6, 1.0), (-7.3, 2.2, 1.3), (-9.0, -0.4, 1.6)] as [(CGFloat, CGFloat, CGFloat)] {
            let t = FX.tree(scale: k); t.position = SCNVector3(x, 0.4, z); scene.rootNode.addChildNode(t)
        }
        let reedsAt: [(CGFloat, CGFloat)] = [(-2.1, -2.2), (-1.7, 2.6), (-2.4, 3.1)]
        for (x, z) in reedsAt {
            let reed = FishBuilder.inked(SCNCapsule(capRadius: 0.07, height: 1.5), UIColor(hex: 0x2F9E44), outline: 1.1)
            reed.pivot = SCNMatrix4MakeTranslation(0, -0.75, 0); reed.position = SCNVector3(x, 0.05, z)
            reed.runAction(.repeatForever(.sequence([.rotateTo(x: 0, y: 0, z: 0.18, duration: 1.6), .rotateTo(x: 0, y: 0, z: -0.18, duration: 1.6)])))
            scene.rootNode.addChildNode(reed)
        }
        let blob = FX.disc(FX.blobShadow, size: 2.4, y: 0.62); blob.position.x = -3.6
        scene.rootNode.addChildNode(blob)

        let cat = PlayerModel.build()
        cat.position = SCNVector3(-3.6, 0.6, 0)
        cat.eulerAngles.y = .pi / 2
        cat.scale = SCNVector3(1.15, 1.15, 1.15)
        scene.rootNode.addChildNode(cat)
        // acena ao chegar; comemora depois de puxar a linha
        ModelAssets.play(fishing ? "cheer" : "wave", on: cat, after: fishing ? 1.6 : 0.6)

        let base = SCNVector3(-3.0, 2.0, 0.4)
        let rod = SCNNode(geometry: SCNCylinder(radius: 0.05, height: 4.2))
        rod.geometry?.materials = [FishBuilder.material(UIColor(hex: 0x8A5A2B))]
        rod.pivot = SCNMatrix4MakeTranslation(0, -2.1, 0)
        rod.position = base
        rod.eulerAngles.z = -1.0
        scene.rootNode.addChildNode(rod)
        if fishing {
            // lançar: puxa para trás e chicoteia
            rod.runAction(.sequence([.rotateTo(x: 0, y: 0, z: -1.45, duration: 0.25), .rotateTo(x: 0, y: 0, z: -0.75, duration: 0.18), .rotateTo(x: 0, y: 0, z: -1.0, duration: 0.3)]))
            rod.runAction(.sequence([.wait(duration: 0.9), .repeat(.sequence([.rotateTo(x: 0, y: 0, z: -1.08, duration: 0.12), .rotateTo(x: 0, y: 0, z: -0.95, duration: 0.12)]), count: 4)]))
        } else {
            rod.runAction(.repeatForever(.sequence([.rotateTo(x: 0, y: 0, z: -1.03, duration: 1.6), .rotateTo(x: 0, y: 0, z: -0.98, duration: 1.6)])))
        }
        let tip = SCNVector3(base.x + 4.2 * 0.84, base.y + 4.2 * 0.54, base.z)
        let bob = SCNVector3(2.8, 0.05, 0.4)
        let dx = bob.x - tip.x, dy = bob.y - tip.y
        let len = sqrt(dx * dx + dy * dy)
        let line = SCNNode(geometry: SCNCylinder(radius: 0.015, height: CGFloat(len)))
        line.geometry?.materials = [FX.glowMaterial(UIColor(white: 1, alpha: 0.9))]
        line.position = SCNVector3((tip.x + bob.x) / 2, (tip.y + bob.y) / 2, base.z)
        line.eulerAngles.z = atan2(-dx, dy)
        scene.rootNode.addChildNode(line)

        let bobber = FishBuilder.inked(SCNSphere(radius: 0.28), UIColor(hex: 0xED1C24))
        bobber.position = bob
        let amp: CGFloat = fishing ? 0.3 : 0.08, dur = fishing ? 0.12 : 1.1
        bobber.runAction(.repeatForever(.sequence([.moveBy(x: 0, y: amp, z: 0, duration: dur), .moveBy(x: 0, y: -amp, z: 0, duration: dur)])))
        scene.rootNode.addChildNode(bobber)

        for i in 0..<3 {
            let r = FX.ripple(radius: 0.5, grow: fishing ? 4 : 3, duration: fishing ? 0.9 : 2.4, delay: Double(i) * (fishing ? 0.3 : 0.8))
            r.position = SCNVector3(bob.x, 0.06, bob.z)
            scene.rootNode.addChildNode(r)
        }

        if fishing {
            // um peixe pula da água; respingos na saída e na volta
            let jumper = FishBuilder.build(FishSpecies.all[0], silhouette: true)
            jumper.scale = SCNVector3(0.8, 0.8, 0.8)
            jumper.position = SCNVector3(bob.x + 0.2, -0.5, bob.z - 0.6)
            jumper.isHidden = true
            scene.rootNode.addChildNode(jumper)
            let start = jumper.position
            let jump = SCNAction.customAction(duration: 0.95) { n, t in
                let u = Float(t) / 0.95
                n.position = SCNVector3(start.x - 1.4 * u, start.y + 4.2 * sin(.pi * u), start.z)
                n.eulerAngles.z = Float(0.9 - 1.8 * u) * -1
            }
            jumper.runAction(.sequence([.wait(duration: 0.95), .unhide(), jump, .hide()]))
            let root = scene.rootNode
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(0.95))
                FX.burst(in: root, at: SCNVector3(start.x, 0.1, start.z), power: 1)
                try? await Task.sleep(for: .seconds(0.95))
                FX.burst(in: root, at: SCNVector3(start.x - 1.4, 0.1, start.z), power: 1.1)
            }
        }

        // sol / lua emissivos (brilham com bloom)
        let orb = SCNNode(geometry: SCNSphere(radius: 1.2))
        let om = FX.glowMaterial(period == .night ? UIColor(hex: 0xFFF6D0) : UIColor(hex: 0xFFE07A))
        om.emission.contents = om.diffuse.contents
        orb.geometry?.materials = [om]
        orb.position = SCNVector3(6, period == .sunset ? 2.5 : 8, -20)
        scene.rootNode.addChildNode(orb)
        let fl = SCNNode(); fl.position = SCNVector3(-1, 1.2, 0)
        fl.addParticleSystem(FX.sparkle(UIColor(hex: 0xFFF2A0), rate: period == .night ? 10 : 3, size: 0.1, radius: 5, rise: 0.25))
        scene.rootNode.addChildNode(fl)
        return scene
    }
}

extension FishScenes {
    /// Pescaria dentro do shopping: corredor com vitrines (sem nomes) e a linha descendo por uma rachadura.
    static func mall(fishing: Bool) -> SCNScene {
        let scene = SCNScene()
        scene.background.contents = UIColor(hex: 0x4A3F52)
        let amb = SCNNode(); amb.light = SCNLight(); amb.light?.type = .ambient; amb.light?.intensity = 650; amb.light?.color = UIColor(hex: 0xFFF1DC)
        let key = SCNNode(); key.light = SCNLight(); key.light?.type = .directional; key.light?.intensity = 500
        key.eulerAngles = SCNVector3(-1.0, 0.4, 0)
        scene.rootNode.addChildNode(amb); scene.rootNode.addChildNode(key)
        let cam = camera(z: 10, fov: 50)
        cam.position = SCNVector3(0.3, 3.8, 10)
        cam.eulerAngles.x = -0.24
        scene.rootNode.addChildNode(cam)

        let floor = SCNPlane(width: 40, height: 30)
        floor.materials = [CrackLandmark.floorMaterial(repeats: 10)]
        let floorNode = SCNNode(geometry: floor); floorNode.eulerAngles.x = -.pi / 2
        scene.rootNode.addChildNode(floorNode)
        let wall = SCNNode(geometry: SCNBox(width: 40, height: 12, length: 0.4, chamferRadius: 0))
        wall.geometry?.materials = [FishBuilder.material(UIColor(hex: 0xF3E3D0))]
        wall.position = SCNVector3(0, 6, -7)
        scene.rootNode.addChildNode(wall)
        for (i, category) in ShopCategory.allCases.enumerated() {
            let x = Float(i - 2) * 4.2
            let window = FishBuilder.inked(SCNBox(width: 3.2, height: 2.8, length: 0.2, chamferRadius: 0.1), UIColor(hex: 0x9FD8EE), outline: 1.04)
            window.position = SCNVector3(x, 1.5, -6.7)
            window.geometry?.firstMaterial?.emission.contents = UIColor(white: 0.25, alpha: 1)
            scene.rootNode.addChildNode(window)
            let awning = FishBuilder.inked(SCNBox(width: 3.6, height: 0.55, length: 0.9, chamferRadius: 0.15), UIColor(hex: category.color), outline: 1.03)
            awning.position = SCNVector3(x, 3.2, -6.4)
            scene.rootNode.addChildNode(awning)
            let shelf = FishBuilder.inked(SCNBox(width: 3, height: 0.14, length: 0.5, chamferRadius: 0.03), UIColor(hex: 0x9A6A3A), outline: 1.03)
            shelf.position = SCNVector3(x, 0.9, -6.4)
            scene.rootNode.addChildNode(shelf)
            let items: [SCNGeometry] = [SCNSphere(radius: 0.32), SCNBox(width: 0.5, height: 0.75, length: 0.3, chamferRadius: 0.1), SCNCone(topRadius: 0.08, bottomRadius: 0.3, height: 0.65)]
            for (j, shape) in items.enumerated() {
                let tint = [UIColor(hex: category.color), UIColor(hex: 0xF5C84B), UIColor(hex: 0xFFF6E6)][(i + j) % 3]
                let item = FishBuilder.inked(shape, tint, outline: 1.07)
                item.position = SCNVector3(x + Float(j - 1) * 0.95, 1.33, -6.35)
                scene.rootNode.addChildNode(item)
            }
            for dx: Float in [-0.55, 0.55] {
                let bar = SCNNode(geometry: SCNBox(width: 0.07, height: 2.8, length: 0.05, chamferRadius: 0))
                bar.geometry?.materials = [FishBuilder.material(UIColor(hex: 0xFFF6E6))]
                bar.position = SCNVector3(x + dx, 1.5, -6.55)
                scene.rootNode.addChildNode(bar)
            }
        }
        for x: Float in [-6.4, 6.4] {
            let column = FishBuilder.inked(SCNCylinder(radius: 0.45, height: 10), UIColor(hex: 0xFFF6E6), outline: 1.04)
            column.position = SCNVector3(x, 5, -3)
            scene.rootNode.addChildNode(column)
        }
        for x: Float in [-4, 0, 4] {
            let lamp = SCNNode(geometry: SCNSphere(radius: 0.3))
            lamp.geometry?.materials = [FX.glowMaterial(UIColor(hex: 0xFFE9A0))]
            lamp.position = SCNVector3(x, 5, -4)
            scene.rootNode.addChildNode(lamp)
        }

        let bob = SCNVector3(1.6, 0.12, 0.6)
        let crack = CrackLandmark.crack(scale: 1.05)
        crack.position = SCNVector3(bob.x, 0.03, bob.z)
        scene.rootNode.addChildNode(crack)

        let cat = PlayerModel.build()
        cat.position = SCNVector3(-2.6, 0, 0.4)
        cat.eulerAngles.y = .pi / 2
        cat.scale = SCNVector3(0.95, 0.95, 0.95)
        scene.rootNode.addChildNode(cat)
        ModelAssets.play(fishing ? "cheer" : "wave", on: cat, after: fishing ? 1.6 : 0.6)

        let base = SCNVector3(-2.0, 1.4, 0.7)
        let tip = SCNVector3(0.6, 3.0, 0.65)
        func stick(_ a: SCNVector3, _ b: SCNVector3, radius: CGFloat, color: UIColor) {
            let dx = b.x - a.x, dy = b.y - a.y
            let node = SCNNode(geometry: SCNCylinder(radius: radius, height: CGFloat(sqrt(dx * dx + dy * dy))))
            node.geometry?.materials = [FishBuilder.material(color)]
            node.position = SCNVector3((a.x + b.x) / 2, (a.y + b.y) / 2, (a.z + b.z) / 2)
            node.eulerAngles.z = atan2(-dx, dy)
            scene.rootNode.addChildNode(node)
        }
        stick(base, tip, radius: 0.05, color: UIColor(hex: 0x8A5A2B))
        stick(tip, bob, radius: 0.015, color: .white)
        let bobber = FishBuilder.inked(SCNSphere(radius: 0.22), UIColor(hex: 0xED1C24))
        bobber.position = bob
        let amp: CGFloat = fishing ? 0.25 : 0.07, dur = fishing ? 0.12 : 1.1
        bobber.runAction(.repeatForever(.sequence([.moveBy(x: 0, y: amp, z: 0, duration: dur), .moveBy(x: 0, y: -amp, z: 0, duration: dur)])))
        scene.rootNode.addChildNode(bobber)
        for i in 0..<3 {
            let ripple = FX.ripple(radius: 0.3, grow: fishing ? 3.5 : 2.5, duration: fishing ? 0.9 : 2.4, delay: Double(i) * (fishing ? 0.3 : 0.8))
            ripple.position = SCNVector3(bob.x, 0.1, bob.z)
            scene.rootNode.addChildNode(ripple)
        }
        if fishing {
            // água jorra da rachadura
            let spray = SCNNode()
            spray.position = bob
            spray.addParticleSystem(FX.sparkle(UIColor(hex: 0x8FE8FF), rate: 60, size: 0.12, radius: 0.5, rise: 3.5))
            scene.rootNode.addChildNode(spray)
        }
        return scene
    }
}

#endif
