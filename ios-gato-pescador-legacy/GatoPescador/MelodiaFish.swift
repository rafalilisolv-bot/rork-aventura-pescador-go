// LEGACY_DISABLED: original 3D/modern implementation kept for reference. Not compiled in iOS 9 legacy target.
#if false
import SceneKit
import UIKit

/// Peixe Melodia: inspirado na personagem enviada.
/// Cabelo laranja longo em degradê com franja, laço amarelo-esverdeado, olhos dourados de anime
/// com cílios e delineado, boca amarela, brincos triangulares vazados, gola alta verde canelada
/// com listras brancas e jaqueta roxa com lapelas e notas musicais douradas nas "mangas".
extension FishBuilder {
    static let mSkin = UIColor(hex: 0xFDD38C)
    static let mPurple = UIColor(hex: 0x4B1C86)
    static let mLapel = UIColor(hex: 0x6A55A3)
    static let mGold = UIColor(hex: 0xFFD21F)
    static let mNote = UIColor(hex: 0xC8962A)
    static let mBow = UIColor(hex: 0xC9C91C)

    static func texMaterial(_ img: UIImage, repeatU: Float = 1) -> SCNMaterial {
        let m = material(.white)
        m.diffuse.contents = img
        m.diffuse.wrapS = .repeat
        m.diffuse.wrapT = .clamp
        m.diffuse.contentsTransform = SCNMatrix4MakeScale(repeatU, 1, 1)
        return m
    }

    /// Malha canelada verde com listras brancas finas, como o suéter.
    static let ribbedKnit: UIImage = UIGraphicsImageRenderer(size: CGSize(width: 64, height: 32)).image { ctx in
        UIColor(hex: 0x0E9A3A).setFill(); ctx.fill(CGRect(x: 0, y: 0, width: 64, height: 32))
        UIColor(hex: 0x0A7F30).setFill()
        for x in stride(from: 0, to: 64, by: 16) { ctx.fill(CGRect(x: x + 9, y: 0, width: 5, height: 32)) }
        UIColor(white: 1, alpha: 0.95).setFill()
        ctx.fill(CGRect(x: 30, y: 0, width: 2, height: 32))
    }

    /// Degradê do cabelo: amarelo-laranja na raiz até ruivo-ferrugem nas pontas, com fios.
    static let hairGradient: UIImage = UIGraphicsImageRenderer(size: CGSize(width: 32, height: 128)).image { ctx in
        let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                           colors: [UIColor(hex: 0xB5401A).cgColor, UIColor(hex: 0xF57C0A).cgColor, UIColor(hex: 0xFFB81C).cgColor] as CFArray,
                           locations: [0, 0.55, 1])!
        ctx.cgContext.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: 128), options: [])
        UIColor(hex: 0xD9620A).withAlphaComponent(0.6).setFill()
        for x: CGFloat in [5, 14, 23] { ctx.fill(CGRect(x: x, y: 10, width: 1.5, height: 100)) }
    }

    static func strokeColored(_ path: UIBezierPath, width: CGFloat, color: UIColor, depth: CGFloat = 0.02) -> SCNNode {
        let n = stroke(path, width: width, depth: depth)
        let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = color
        n.geometry?.materials = [m]
        return n
    }

    static func flat(_ path: UIBezierPath, _ color: UIColor, depth: CGFloat = 0.025) -> SCNNode {
        let g = SCNShape(path: path, extrusionDepth: depth)
        g.materials = [material(color)]
        let n = SCNNode(geometry: g)
        n.addChildNode(stroke(path, width: 0.018, depth: depth + 0.006))
        return n
    }

    static func note(_ color: UIColor, scale: CGFloat = 1) -> SCNNode {
        // colcheia: cabeça oval + haste + bandeirinha, como na jaqueta
        let p = UIBezierPath(ovalIn: CGRect(x: -0.05, y: -0.035, width: 0.1, height: 0.07))
        let stem = UIBezierPath(rect: CGRect(x: 0.035, y: 0, width: 0.018, height: 0.17))
        let flag = UIBezierPath()
        flag.move(to: CGPoint(x: 0.035, y: 0.17)); flag.addLine(to: CGPoint(x: 0.11, y: 0.13))
        flag.addLine(to: CGPoint(x: 0.11, y: 0.10)); flag.addLine(to: CGPoint(x: 0.05, y: 0.135)); flag.close()
        p.append(stem); p.append(flag)
        let g = SCNShape(path: p, extrusionDepth: 0.012)
        g.materials = [material(color)]
        let n = SCNNode(geometry: g)
        n.scale = SCNVector3(scale, scale, scale)
        return n
    }

    static func animeEye(side: CGFloat) -> SCNNode {
        // geometria voltada para +z local; o nó gira para o lado do peixe
        let eye = SCNNode()
        let sclera = inked(SCNSphere(radius: 0.13), .white, outline: 1.08)
        sclera.scale = SCNVector3(1.2, 1.0, 0.32)
        eye.addChildNode(sclera)
        let iris = SCNNode(geometry: SCNSphere(radius: 0.09))
        iris.geometry?.materials = [{ let m = material(UIColor(hex: 0xF5B400)); m.emission.contents = UIColor(hex: 0x6A4400); return m }()]
        iris.scale = SCNVector3(1, 1.12, 0.35); iris.position = SCNVector3(0, -0.01, 0.028)
        eye.addChildNode(iris)
        let ring = SCNNode(geometry: SCNTorus(ringRadius: 0.082, pipeRadius: 0.009))
        ring.geometry?.materials = [material(UIColor(hex: 0xB86F00))]
        ring.eulerAngles.x = .pi / 2; ring.scale = SCNVector3(1, 1, 1.12); ring.position = SCNVector3(0, -0.01, 0.06)
        eye.addChildNode(ring)
        let pupil = black(); pupil.scale = SCNVector3(0.42, 0.5, 0.2); pupil.position = SCNVector3(0, -0.005, 0.062)
        eye.addChildNode(pupil)
        for (x, y, r) in [(CGFloat(0.03), CGFloat(0.035), CGFloat(0.026)), (-0.03, -0.035, 0.013)] {
            let h = SCNNode(geometry: SCNSphere(radius: r))
            h.geometry?.materials = [{ let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = UIColor.white; return m }()]
            h.position = SCNVector3(x, y, 0.075)
            eye.addChildNode(h)
        }
        // pálpebra pesada (olhar sério) + linha de cílios grossa
        let lid = SCNNode(geometry: SCNSphere(radius: 0.135))
        lid.geometry?.materials = [material(mSkin)]
        lid.scale = SCNVector3(1.24, 0.5, 0.36); lid.position = SCNVector3(0, 0.1, 0.012)
        eye.addChildNode(lid)
        let back: CGFloat = side > 0 ? -1 : 1   // canto externo do olho = para trás do peixe
        let lash = UIBezierPath()
        lash.move(to: CGPoint(x: -0.155 * back, y: 0.03))
        lash.addQuadCurve(to: CGPoint(x: 0.16 * back, y: 0.05), controlPoint: CGPoint(x: 0, y: 0.1))
        lash.addLine(to: CGPoint(x: 0.21 * back, y: 0.1))   // delineado puxado
        let lashN = stroke(lash, width: 0.026, depth: 0.02); lashN.position.z = 0.06
        eye.addChildNode(lashN)
        for i in 0..<3 {
            let l = UIBezierPath()
            let x = (0.06 + CGFloat(i) * 0.04) * back
            l.move(to: CGPoint(x: x, y: 0.06)); l.addLine(to: CGPoint(x: x + 0.03 * back, y: 0.1 + CGFloat(i) * 0.01))
            let ln = stroke(l, width: 0.012); ln.position.z = 0.06
            eye.addChildNode(ln)
        }
        let low = UIBezierPath()
        low.move(to: CGPoint(x: -0.1, y: -0.12)); low.addQuadCurve(to: CGPoint(x: 0.1, y: -0.11), controlPoint: CGPoint(x: 0, y: -0.15))
        let lowN = stroke(low, width: 0.008); lowN.position.z = 0.045
        eye.addChildNode(lowN)
        // sobrancelha franzida
        let brow = UIBezierPath()
        brow.move(to: CGPoint(x: 0.13 * back, y: 0.2)); brow.addQuadCurve(to: CGPoint(x: -0.12 * back, y: 0.15), controlPoint: CGPoint(x: 0, y: 0.21))
        let browN = stroke(brow, width: 0.014); browN.position.z = 0.04
        eye.addChildNode(browN)
        return eye
    }

    static func buildMelodia(silhouette: Bool) -> SCNNode {
        let root = SCNNode()

        // corpo = jaqueta roxa
        let bodyG = SCNSphere(radius: 0.5); bodyG.segmentCount = GFX.segments
        let body = inked(bodyG, mPurple)
        body.scale = SCNVector3(1.15, 1.0, 0.9)
        root.addChildNode(body)

        // peito = suéter verde canelado aparecendo entre as lapelas
        let chestG = SCNSphere(radius: 0.42); chestG.segmentCount = GFX.segments
        let chest = inked(chestG, .white, outline: 1.04)
        chest.geometry?.materials = [texMaterial(ribbedKnit, repeatU: 10)]
        chest.scale = SCNVector3(0.95, 0.92, 1.12); chest.position = SCNVector3(0.12, -0.1, 0)
        root.addChildNode(chest)

        // lapelas da jaqueta (roxo mais claro)
        for side: CGFloat in [1, -1] {
            let p = UIBezierPath()
            p.move(to: CGPoint(x: 0.2, y: 0.3)); p.addLine(to: CGPoint(x: -0.12, y: 0.26))
            p.addLine(to: CGPoint(x: -0.02, y: 0.05)); p.addLine(to: CGPoint(x: -0.16, y: 0.0))
            p.addLine(to: CGPoint(x: 0.02, y: -0.32)); p.close()
            if side < 0 { p.apply(CGAffineTransform(scaleX: -1, y: 1)) }
            let lapel = flat(p, mLapel)
            lapel.position = SCNVector3(-0.1, 0, side * 0.445)
            if side < 0 { lapel.eulerAngles.y = .pi }
            root.addChildNode(lapel)
        }

        // rosto
        let faceG = SCNSphere(radius: 0.36); faceG.segmentCount = GFX.segments
        let face = inked(faceG, mSkin, outline: 1.05)
        face.scale = SCNVector3(0.85, 1.0, 1.0); face.position = SCNVector3(0.36, 0.05, 0)
        root.addChildNode(face)
        // gola alta canelada
        let collarG = SCNTorus(ringRadius: 0.33, pipeRadius: 0.085)
        let collar = inked(collarG, .white, outline: 1.06)
        collar.geometry?.materials = [texMaterial(ribbedKnit, repeatU: 14)]
        collar.eulerAngles.z = .pi / 2; collar.position = SCNVector3(0.43, -0.02, 0)
        root.addChildNode(collar)

        // olhos dourados
        for side: CGFloat in [1, -1] {
            let e = animeEye(side: side)
            e.position = SCNVector3(0.5, 0.1, side * 0.29)
            e.eulerAngles.y = side > 0 ? 0.55 : .pi - 0.55
            root.addChildNode(e)
        }
        // nariz e boca amarela
        let nose = UIBezierPath(); nose.move(to: CGPoint(x: 0, y: 0.03)); nose.addQuadCurve(to: CGPoint(x: 0.0, y: -0.03), controlPoint: CGPoint(x: 0.03, y: 0))
        let noseN = stroke(nose, width: 0.01); noseN.eulerAngles.y = .pi / 2; noseN.position = SCNVector3(0.668, 0.0, 0)
        root.addChildNode(noseN)
        for (y, sy) in [(CGFloat(-0.105), CGFloat(0.55)), (-0.145, 0.7)] {
            let lip = inked(SCNSphere(radius: 0.05), UIColor(hex: 0xF2BE00), outline: 1.12)
            lip.scale = SCNVector3(0.45, Float(sy), 1.5); lip.position = SCNVector3(0.64, Float(y), 0)
            root.addChildNode(lip)
        }

        // brincos triangulares vazados (dourados)
        for side: CGFloat in [1, -1] {
            let t = UIBezierPath()
            t.move(to: CGPoint(x: 0, y: 0)); t.addLine(to: CGPoint(x: -0.08, y: -0.18)); t.addLine(to: CGPoint(x: 0.08, y: -0.18)); t.close()
            let ring = strokeColored(t, width: 0.022, color: mGold, depth: 0.02)
            ring.addChildNode(stroke(UIBezierPath(cgPath: t.cgPath), width: 0.034, depth: 0.012))
            ring.position = SCNVector3(0.32, -0.1, side * 0.37)
            if side < 0 { ring.eulerAngles.y = .pi }
            ring.runAction(.repeatForever(.sequence([.rotateBy(x: 0.25, y: 0, z: 0, duration: 0.9), .rotateBy(x: -0.25, y: 0, z: 0, duration: 0.9)])))
            root.addChildNode(ring)
        }

        // cabelo: topo, franja e mechas longas esvoaçantes
        let hairM = texMaterial(hairGradient)
        let capG = SCNSphere(radius: 0.38); capG.materials = [hairM]
        let cap = SCNNode(geometry: capG)
        cap.scale = SCNVector3(1.02, 0.62, 1.08); cap.position = SCNVector3(0.3, 0.33, 0)
        let capO = SCNNode(geometry: { let g = SCNSphere(radius: 0.38); let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = UIColor.black; m.cullMode = .front; g.materials = [m]; return g }())
        capO.scale = SCNVector3(1.05, 1.05, 1.05); cap.addChildNode(capO)
        root.addChildNode(cap)
        let bangs: [(CGFloat, CGFloat, Float, CGFloat)] = [(-0.2, 0.22, 0.25, 0.2), (-0.07, 0.2, 0.1, 0.24), (0.06, 0.2, -0.05, 0.22), (0.19, 0.12, -0.3, 0.42)]
        for (z, y, tilt, h) in bangs {
            let g = SCNCone(topRadius: 0, bottomRadius: 0.085, height: h)
            g.materials = [hairM]
            let n = inked(g, .white, outline: 1.08); n.geometry?.materials = [hairM]
            n.scale = SCNVector3(0.55, 1, 1)
            n.eulerAngles = SCNVector3(Float.pi + tilt, 0, -0.35)
            n.position = SCNVector3(0.57, Float(y), Float(z))
            root.addChildNode(n)
        }
        let strands: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [(0.38, 0.0, 1.35, 0.2), (0.26, 0.24, 1.15, 0.15), (0.26, -0.24, 1.2, 0.15), (0.12, 0.33, 0.95, 0.12), (0.12, -0.33, 1.0, 0.12), (0.45, 0.14, 1.05, 0.13)]
        for (i, (y, z, len, r)) in strands.enumerated() {
            let pivot = SCNNode(); pivot.name = "hair"
            pivot.position = SCNVector3(0.22, Float(y), Float(z))
            let g = SCNCone(topRadius: 0.01, bottomRadius: r, height: len)
            let n = inked(g, .white, outline: 1.06); n.geometry?.materials = [hairM]
            n.eulerAngles.z = .pi / 2
            n.scale = SCNVector3(1, 1, 0.55)
            n.position = SCNVector3(-Float(len) / 2, 0, 0)
            pivot.eulerAngles.z = Float(i % 3) * 0.06 - 0.03
            pivot.addChildNode(n)
            root.addChildNode(pivot)
        }

        // laço amarelo-esverdeado no topo
        let bow = SCNNode(); bow.position = SCNVector3(0.18, 0.58, 0)
        for side: Float in [1, -1] {
            let loop = inked(SCNSphere(radius: 0.14), mBow, outline: 1.09)
            loop.scale = SCNVector3(0.5, 0.75, 1.0)
            loop.position = SCNVector3(0, 0.02, side * 0.14)
            loop.eulerAngles.x = side * 0.45
            bow.addChildNode(loop)
            let tail = inked(SCNCone(topRadius: 0.0, bottomRadius: 0.05, height: 0.2), mBow, outline: 1.1)
            tail.eulerAngles = SCNVector3(side * 0.5, 0, 0.6)
            tail.position = SCNVector3(-0.08, -0.08, side * 0.06)
            bow.addChildNode(tail)
        }
        bow.addChildNode(inked(SCNSphere(radius: 0.065), mBow, outline: 1.12))
        root.addChildNode(bow)

        // mangas = nadadeiras peitorais roxas com notas douradas
        for side: CGFloat in [-1, 1] {
            let pec = SCNNode(); pec.name = "pec"
            pec.position = SCNVector3(0.02, -0.16, side * 0.42)
            let fin = inked(SCNCone(topRadius: 0.03, bottomRadius: 0.13, height: 0.38), mPurple, outline: 1.08)
            fin.eulerAngles = SCNVector3(0, 0, .pi / 2 + 0.5)
            fin.scale = SCNVector3(1, 1, 0.38)
            fin.position = SCNVector3(-0.16, -0.06, side * 0.05)
            pec.addChildNode(fin)
            let n = note(mNote, scale: 0.75)
            n.position = SCNVector3(-0.2, -0.1, side * 0.1)
            if side < 0 { n.eulerAngles.y = .pi }
            pec.addChildNode(n)
            pec.eulerAngles.x = Float(side) * 0.5
            root.addChildNode(pec)
        }
        // notas douradas também nas costas da jaqueta
        for side: CGFloat in [1, -1] {
            let n = note(mNote, scale: 1.1)
            n.position = SCNVector3(-0.32, -0.08, side * 0.36)
            n.eulerAngles.y = side > 0 ? -0.6 : .pi + 0.6
            root.addChildNode(n)
        }

        // cauda roxa da jaqueta
        let pivot = SCNNode(); pivot.name = "tail"
        pivot.position = SCNVector3(-0.5, 0, 0)
        let cone = inked(SCNCone(topRadius: 0, bottomRadius: 0.34, height: 0.55), mPurple)
        cone.eulerAngles.z = -.pi / 2; cone.scale = SCNVector3(1, 1, 0.3); cone.position = SCNVector3(-0.275, 0, 0)
        pivot.addChildNode(cone)
        root.addChildNode(pivot)

        if silhouette { makeSilhouette(root) }
        return root
    }
}

#endif
