// LEGACY_DISABLED: original 3D/modern implementation kept for reference. Not compiled in iOS 9 legacy target.
#if false
import SceneKit
import UIKit

/// Loja no mapa: casinha com toldo na cor do ramo e placa só com o ícone.
enum ShopLandmark {
    static func build(_ shop: LocalShop) -> SCNNode {
        let root = SCNNode()
        root.name = "shop:\(shop.id)"
        let color = UIColor(hex: shop.category.color)
        let house = FishBuilder.inked(SCNBox(width: 5, height: 3.4, length: 3.6, chamferRadius: 0.2), UIColor(hex: 0xFFF6E6), outline: 1.03)
        house.position.y = 1.7
        root.addChildNode(house)
        let awning = FishBuilder.inked(SCNBox(width: 5.6, height: 0.7, length: 1.4, chamferRadius: 0.2), color, outline: 1.04)
        awning.position = SCNVector3(0, 2.8, 2.2)
        awning.eulerAngles.x = 0.3
        root.addChildNode(awning)
        let door = FishBuilder.inked(SCNBox(width: 1.3, height: 2, length: 0.15, chamferRadius: 0.1), color, outline: 1.05)
        door.position = SCNVector3(0, 1, 1.86)
        root.addChildNode(door)
        let cream = UIColor(hex: 0xFFF6E6), wood = UIColor(hex: 0x9A6A3A)
        func add(_ g: SCNGeometry, _ c: UIColor, _ x: Float, _ y: Float, _ z: Float, outline: CGFloat = 1.05) -> SCNNode {
            let n = FishBuilder.inked(g, c, outline: outline)
            n.position = SCNVector3(x, y, z)
            root.addChildNode(n)
            return n
        }
        _ = add(SCNBox(width: 5.4, height: 0.4, length: 4, chamferRadius: 0.1), color, 0, 3.6, 0, outline: 1.03)
        _ = add(SCNBox(width: 3.8, height: 0.7, length: 2.8, chamferRadius: 0.2), cream, 0, 4.1, 0, outline: 1.03)
        _ = add(SCNBox(width: 6, height: 0.2, length: 4.6, chamferRadius: 0.05), UIColor(hex: 0xD9CCB4), 0, 0.1, 0.2, outline: 1.02)
        for i in 0..<4 {
            _ = add(SCNBox(width: 0.7, height: 0.75, length: 1.45, chamferRadius: 0.1), cream, -2.1 + Float(i) * 1.4, 2.82, 2.22, outline: 1.02)
                .eulerAngles.x = 0.3
        }
        for x: Float in [-1.65, 1.65] {
            _ = add(SCNBox(width: 1.3, height: 1.2, length: 0.12, chamferRadius: 0.1), UIColor(hex: 0x9FD8EE), x, 1.45, 1.86)
            _ = add(SCNBox(width: 0.08, height: 1.2, length: 0.04, chamferRadius: 0), cream, x, 1.45, 1.95, outline: 1.0)
            _ = add(SCNBox(width: 1.4, height: 0.3, length: 0.35, chamferRadius: 0.08), wood, x, 0.7, 2.05)
            for dx: Float in [-0.45, 0, 0.45] { _ = add(SCNSphere(radius: 0.18), UIColor(hex: dx == 0 ? 0xFF7D9C : 0x4CBF5A), x + dx, 0.95, 2.1) }
        }
        _ = add(SCNSphere(radius: 0.12), UIColor(hex: 0xF5C84B), 0.35, 1, 1.98)

        let size = CGSize(width: 160, height: 160)
        let image = UIGraphicsImageRenderer(size: size).image { _ in
            let circle = UIBezierPath(ovalIn: CGRect(x: 8, y: 8, width: 144, height: 144))
            color.setFill(); circle.fill()
            UIColor(hex: 0x1B1B1F).setStroke(); circle.lineWidth = 10; circle.stroke()
            let config = UIImage.SymbolConfiguration(pointSize: 64, weight: .bold)
            if let icon = UIImage(systemName: shop.category.icon, withConfiguration: config)?.withTintColor(.white, renderingMode: .alwaysOriginal) {
                icon.draw(at: CGPoint(x: (size.width - icon.size.width) / 2, y: (size.height - icon.size.height) / 2))
            }
        }
        let plane = SCNPlane(width: 3.2, height: 3.2)
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = image
        plane.materials = [material]
        let sign = SCNNode(geometry: plane)
        sign.position.y = 6.4
        sign.constraints = [SCNBillboardConstraint()]
        sign.runAction(.repeatForever(.sequence([.moveBy(x: 0, y: 0.5, z: 0, duration: 1), .moveBy(x: 0, y: -0.5, z: 0, duration: 1)])))
        root.addChildNode(sign)
        return root
    }
}

enum CrackLandmark {
    /// Rachadura no piso com água brilhando por baixo.
    static func crack(scale: Float = 1) -> SCNNode {
        let root = SCNNode()
        let hole = SCNNode(geometry: SCNCylinder(radius: 1.5, height: 0.04))
        hole.geometry?.materials = [FX.glowMaterial(UIColor(hex: 0x1FB6E8))]
        hole.scale = SCNVector3(1.4, 1, 0.9)
        root.addChildNode(hole)
        let dark = FX.glowMaterial(UIColor(hex: 0x2A2320))
        for i in 0..<7 {
            let angle = Float(i) * .pi * 2 / 7 + Float(i % 2) * 0.25
            var x = cos(angle) * 1.7, z = sin(angle) * 1.2
            var heading = angle
            for j in 0..<3 {
                let length = 1.1 - Float(j) * 0.25
                heading += (i + j) % 2 == 0 ? 0.5 : -0.5
                let segment = SCNNode(geometry: SCNBox(width: CGFloat(length), height: 0.05, length: CGFloat(0.28 - Float(j) * 0.08), chamferRadius: 0))
                segment.geometry?.materials = [dark]
                segment.position = SCNVector3(x + cos(heading) * length / 2, 0.02, z + sin(heading) * length / 2)
                segment.eulerAngles.y = -heading
                root.addChildNode(segment)
                x += cos(heading) * length
                z += sin(heading) * length
            }
        }
        for i in 0..<9 {
            let angle = Float(i) * 0.698
            let stone = FishBuilder.inked(SCNBox(width: 0.34, height: 0.14, length: 0.24, chamferRadius: 0.05), UIColor(hex: i % 2 == 0 ? 0xD9CCB4 : 0xB3A58C), outline: 1.08)
            stone.position = SCNVector3(cos(angle) * 2.25, 0.08, sin(angle) * 1.5)
            stone.eulerAngles = SCNVector3(0.2, angle * 2, 0.15)
            root.addChildNode(stone)
        }
        root.scale = SCNVector3(scale, scale, scale)
        return root
    }

    static func build(_ spot: Lake, reachable: Bool) -> SCNNode {
        let root = SCNNode()
        root.name = "lake:\(spot.id)"
        let crack = crack(scale: 1.3)
        crack.position.y = 0.1
        root.addChildNode(crack)
        for i in 0..<2 {
            let ripple = FX.ripple(radius: 0.6, grow: 3, duration: 2.4, delay: Double(i) * 1.2, color: UIColor(hex: reachable ? 0x7FE3FF : 0xB9BED0))
            ripple.position.y = 0.2
            root.addChildNode(ripple)
        }
        if reachable {
            let sparkle = SCNNode()
            sparkle.position.y = 0.5
            sparkle.addParticleSystem(FX.sparkle(UIColor(hex: 0xBFF1FF), rate: 8, size: 0.2, radius: 1.6, rise: 1.4))
            root.addChildNode(sparkle)
        }
        let hit = SCNNode(geometry: SCNCylinder(radius: 4, height: 5))
        hit.geometry?.firstMaterial?.transparency = 0.01
        root.addChildNode(hit)
        return root
    }

    /// Piso de porcelanato em quadrados.
    static func floorMaterial(repeats: Float) -> SCNMaterial {
        let image = UIGraphicsImageRenderer(size: CGSize(width: 128, height: 128)).image { context in
            for x in 0..<2 {
                for y in 0..<2 {
                    UIColor(hex: (x + y) % 2 == 0 ? 0xEDE4D3 : 0xD9CCB4).setFill()
                    context.fill(CGRect(x: x * 64, y: y * 64, width: 64, height: 64))
                }
            }
            UIColor(hex: 0xB3A58C).setStroke()
            for i in 0...2 {
                context.cgContext.stroke(CGRect(x: i * 64 - 1, y: 0, width: 2, height: 128))
                context.cgContext.stroke(CGRect(x: 0, y: i * 64 - 1, width: 128, height: 2))
            }
        }
        let m = SCNMaterial()
        m.lightingModel = .blinn
        m.diffuse.contents = image
        m.diffuse.wrapS = .repeat
        m.diffuse.wrapT = .repeat
        m.diffuse.mipFilter = .linear
        m.diffuse.contentsTransform = SCNMatrix4MakeScale(repeats, repeats, 1)
        return m
    }
}

#endif
