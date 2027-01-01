// LEGACY_DISABLED: original 3D/modern implementation kept for reference. Not compiled in iOS 9 legacy target.
#if false
import SceneKit
import UIKit

/// Acabamento dos peixes desenhados por código: corpo afinado, pele pintada e nadadeiras com raios.
enum FishArt {
    private static var skins: [String: UIImage] = [:]

    static func seed(_ s: FishSpecies) -> Int { s.id.utf8.reduce(7) { ($0 &* 31 &+ Int($1)) & 0xFFFFFF } }

    /// Esfera com os polos no nariz e na cauda: u vai do nariz à cauda, v dá a volta a partir do dorso.
    static func body() -> SCNGeometry {
        let rings = GFX.high ? 40 : 24, around = GFX.high ? 48 : 28
        var points: [SCNVector3] = [], normals: [SCNVector3] = [], uvs: [CGPoint] = []
        var indices: [Int32] = []
        for i in 0...rings {
            let theta = Float(i) / Float(rings) * .pi
            for j in 0...around {
                let phi = Float(j) / Float(around) * 2 * .pi
                let n = SIMD3<Float>(cos(theta), sin(theta) * cos(phi), sin(theta) * sin(phi))
                let back = max(0, -n.x)
                let taper = 1 - 0.3 * back * back // afina em direção à cauda
                points.append(SCNVector3(n.x * 0.5, n.y * 0.5 * taper, n.z * 0.5 * taper))
                normals.append(SCNVector3(n.x, n.y, n.z))
                uvs.append(CGPoint(x: CGFloat(i) / CGFloat(rings), y: CGFloat(j) / CGFloat(around)))
            }
        }
        let row = Int32(around + 1)
        for i in 0..<Int32(rings) {
            for j in 0..<Int32(around) {
                let a = i * row + j, b = a + row
                indices += [a, b, a + 1, a + 1, b, b + 1]
            }
        }
        return SCNGeometry(sources: [SCNGeometrySource(vertices: points), SCNGeometrySource(normals: normals), SCNGeometrySource(textureCoordinates: uvs)],
                           elements: [SCNGeometryElement(indices: indices, primitiveType: .triangles)])
    }

    /// Pele: dorso mais escuro, barriga clara, guelra, escamas e um padrão próprio de cada espécie.
    static func skin(_ s: FishSpecies) -> UIImage {
        if let image = skins[s.id] { return image }
        let body = UIColor(hex: s.look.body), fin = UIColor(hex: s.look.fin), accent = UIColor(hex: s.look.accent)
        let back = WorldPalette.mixc(body, fin, 0.55), belly = WorldPalette.mixc(body, .white, 0.6)
        let w: CGFloat = 512, h: CGFloat = 256
        let seed = seed(s)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let image = UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: format).image { context in
            let cg = context.cgContext
            let colors = [back, body, belly, body, back].map(\.cgColor) as CFArray
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.22, 0.5, 0.78, 1]) {
                cg.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: h), options: [])
            }
            // padrão da espécie, só no corpo (o rosto fica limpo)
            if s.look.extras.contains(.spots) {
                for i in 0..<34 {
                    let r = CGFloat(7 + (seed >> (i % 9)) % 9)
                    let x = w * 0.42 + CGFloat((seed &+ i * 97) % 260), y = CGFloat((seed / 3 &+ i * 53) % 256)
                    accent.setFill()
                    cg.fillEllipse(in: CGRect(x: x, y: y, width: r * 1.3, height: r))
                }
            } else if seed % 3 == 0 {
                fin.withAlphaComponent(0.55).setFill()
                for x: CGFloat in [0.5, 0.64, 0.78] {
                    let path = UIBezierPath()
                    path.move(to: CGPoint(x: w * x, y: 0))
                    path.addQuadCurve(to: CGPoint(x: w * x, y: h), controlPoint: CGPoint(x: w * (x + 0.1), y: h / 2))
                    path.addLine(to: CGPoint(x: w * x + 22, y: h))
                    path.addQuadCurve(to: CGPoint(x: w * x + 22, y: 0), controlPoint: CGPoint(x: w * (x + 0.1) + 22, y: h / 2))
                    path.close()
                    path.fill()
                }
            } else if seed % 3 == 1 {
                accent.withAlphaComponent(0.8).setFill()
                for y in [h * 0.25, h * 0.75] {
                    UIBezierPath(roundedRect: CGRect(x: w * 0.42, y: y - 8, width: w * 0.55, height: 16), cornerRadius: 8).fill()
                }
            }
            // escamas
            cg.setLineWidth(2.5)
            var column = 0
            for x in stride(from: w * 0.45, to: w * 0.95, by: 24) {
                for y in stride(from: CGFloat(column % 2) * 11, to: h, by: 22) {
                    cg.setStrokeColor(UIColor.white.withAlphaComponent(0.55).cgColor)
                    cg.addArc(center: CGPoint(x: x, y: y), radius: 12, startAngle: -.pi / 2.4, endAngle: .pi / 2.4, clockwise: false)
                    cg.strokePath()
                    cg.setStrokeColor(UIColor.black.withAlphaComponent(0.16).cgColor)
                    cg.addArc(center: CGPoint(x: x + 3, y: y), radius: 12, startAngle: -.pi / 2.4, endAngle: .pi / 2.4, clockwise: false)
                    cg.strokePath()
                }
                column += 1
            }
            // guelra
            cg.setLineWidth(5)
            cg.setStrokeColor(UIColor.black.withAlphaComponent(0.3).cgColor)
            cg.move(to: CGPoint(x: w * 0.38, y: h * 0.1))
            cg.addQuadCurve(to: CGPoint(x: w * 0.38, y: h * 0.9), control: CGPoint(x: w * 0.47, y: h * 0.5))
            cg.strokePath()
        }
        skins[s.id] = image
        return image
    }

    private static func ray(from a: CGPoint, to b: CGPoint) -> UIBezierPath {
        let p = UIBezierPath()
        p.move(to: a)
        p.addLine(to: b)
        return p
    }

    /// Nadadeira chata com contorno e raios; a base fica na origem.
    private static func fin(_ path: UIBezierPath, color: UIColor, rays: [(CGPoint, CGPoint)]) -> SCNNode {
        path.flatness = 0.004
        let shape = SCNShape(path: path, extrusionDepth: 0.045)
        shape.chamferRadius = 0.01
        let node = FishBuilder.inked(shape, color, outline: 1.06)
        for side: Float in [-0.03, 0.03] {
            for (a, b) in rays {
                let line = FishBuilder.stroke(ray(from: a, to: b), width: 0.012, depth: 0.004)
                line.opacity = 0.4
                line.position.z = side
                node.addChildNode(line)
            }
        }
        return node
    }

    /// Três formatos de cauda: forquilha, leque e véu.
    static func tail(_ s: FishSpecies, color: UIColor) -> SCNNode {
        let p = UIBezierPath()
        p.move(to: CGPoint(x: 0.06, y: 0.07))
        var rays: [(CGPoint, CGPoint)] = []
        switch seed(s) % 3 {
        case 0:
            p.addQuadCurve(to: CGPoint(x: -0.5, y: 0.38), controlPoint: CGPoint(x: -0.2, y: 0.3))
            p.addQuadCurve(to: CGPoint(x: -0.26, y: 0), controlPoint: CGPoint(x: -0.3, y: 0.16))
            p.addQuadCurve(to: CGPoint(x: -0.5, y: -0.38), controlPoint: CGPoint(x: -0.3, y: -0.16))
            p.addQuadCurve(to: CGPoint(x: 0.06, y: -0.07), controlPoint: CGPoint(x: -0.2, y: -0.3))
            rays = [(.zero, CGPoint(x: -0.4, y: 0.29)), (.zero, CGPoint(x: -0.22, y: 0.07)), (.zero, CGPoint(x: -0.22, y: -0.07)), (.zero, CGPoint(x: -0.4, y: -0.29))]
        case 1:
            p.addQuadCurve(to: CGPoint(x: -0.42, y: 0.34), controlPoint: CGPoint(x: -0.2, y: 0.34))
            p.addQuadCurve(to: CGPoint(x: -0.42, y: -0.34), controlPoint: CGPoint(x: -0.68, y: 0))
            p.addQuadCurve(to: CGPoint(x: 0.06, y: -0.07), controlPoint: CGPoint(x: -0.2, y: -0.34))
            rays = [(.zero, CGPoint(x: -0.4, y: 0.25)), (.zero, CGPoint(x: -0.48, y: 0.09)), (.zero, CGPoint(x: -0.48, y: -0.09)), (.zero, CGPoint(x: -0.4, y: -0.25))]
        default:
            p.addCurve(to: CGPoint(x: -0.68, y: 0.34), controlPoint1: CGPoint(x: -0.2, y: 0.36), controlPoint2: CGPoint(x: -0.45, y: 0.42))
            p.addCurve(to: CGPoint(x: -0.4, y: 0), controlPoint1: CGPoint(x: -0.55, y: 0.18), controlPoint2: CGPoint(x: -0.45, y: 0.12))
            p.addCurve(to: CGPoint(x: -0.6, y: -0.4), controlPoint1: CGPoint(x: -0.6, y: -0.12), controlPoint2: CGPoint(x: -0.55, y: -0.25))
            p.addCurve(to: CGPoint(x: 0.06, y: -0.07), controlPoint1: CGPoint(x: -0.3, y: -0.4), controlPoint2: CGPoint(x: -0.15, y: -0.3))
            rays = [(.zero, CGPoint(x: -0.55, y: 0.29)), (.zero, CGPoint(x: -0.36, y: 0.04)), (.zero, CGPoint(x: -0.48, y: -0.29))]
        }
        p.close()
        return fin(p, color: color, rays: rays)
    }

    static func dorsal(color: UIColor, size: CGFloat) -> SCNNode {
        let p = UIBezierPath()
        p.move(to: CGPoint(x: 0.22 * size, y: -0.05))
        p.addQuadCurve(to: CGPoint(x: -0.24 * size, y: 0.34 * size), controlPoint: CGPoint(x: 0.1 * size, y: 0.32 * size))
        p.addQuadCurve(to: CGPoint(x: -0.26 * size, y: -0.05), controlPoint: CGPoint(x: -0.14 * size, y: 0.12 * size))
        p.close()
        let rays = [(CGPoint(x: 0.08 * size, y: 0), CGPoint(x: -0.14 * size, y: 0.26 * size)),
                    (CGPoint(x: -0.06 * size, y: 0), CGPoint(x: -0.19 * size, y: 0.2 * size))]
        return fin(p, color: color, rays: rays)
    }

    static func pectoral(color: UIColor) -> SCNNode {
        let p = UIBezierPath()
        p.move(to: CGPoint(x: 0.03, y: 0.04))
        p.addQuadCurve(to: CGPoint(x: -0.3, y: -0.02), controlPoint: CGPoint(x: -0.14, y: 0.14))
        p.addQuadCurve(to: CGPoint(x: 0.01, y: -0.06), controlPoint: CGPoint(x: -0.24, y: -0.22))
        p.close()
        return fin(p, color: color, rays: [(.zero, CGPoint(x: -0.23, y: 0)), (.zero, CGPoint(x: -0.2, y: -0.09))])
    }
}

#endif
