// LEGACY_DISABLED: original 3D/modern implementation kept for reference. Not compiled in iOS 9 legacy target.
#if false
import UIKit

struct WorldPalette {
    var ground, park, water, road, wall, roof: UIColor
    var ambient, sun: UIColor
    var ambientI, sunI: CGFloat
    var fog: UIColor
    var fogEnd: CGFloat

    static func skyColors(_ p: TimeOfDay) -> (UIColor, UIColor) {
        switch p {
        case .morning: return (UIColor(hex: 0x5BB8F5), UIColor(hex: 0xCDEBFF))
        case .afternoon: return (UIColor(hex: 0x2F9BEA), UIColor(hex: 0xBFE6FF))
        case .sunset: return (UIColor(hex: 0x5B3FA0), UIColor(hex: 0xFFA46B))
        case .night: return (UIColor(hex: 0x0B1050), UIColor(hex: 0x4A56C4))
        }
    }

    static func mixc(_ a: UIColor, _ b: UIColor, _ t: CGFloat) -> UIColor {
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        a.getRed(&r1, green: &g1, blue: &b1, alpha: &a1); b.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        return UIColor(red: r1 + (r2 - r1) * t, green: g1 + (g2 - g1) * t, blue: b1 + (b2 - b1) * t, alpha: 1)
    }

    static func make(_ period: TimeOfDay, _ weather: WeatherKind) -> WorldPalette {
        var p: WorldPalette
        switch period {
        case .morning:
            p = WorldPalette(ground: UIColor(hex: 0xDCEBB8), park: UIColor(hex: 0x93D96F), water: UIColor(hex: 0x6EC6F0), road: UIColor(hex: 0xFFFFFF), wall: UIColor(hex: 0xEADFC8), roof: UIColor(hex: 0xF2A58C),
                             ambient: UIColor(hex: 0xFFFFFF), sun: UIColor(hex: 0xFFF0C8), ambientI: 800, sunI: 850, fog: skyColors(.morning).1, fogEnd: 650)
        case .afternoon:
            p = WorldPalette(ground: UIColor(hex: 0xE6EDC8), park: UIColor(hex: 0x7ED957), water: UIColor(hex: 0x4BB3F0), road: UIColor(hex: 0xFFFFFF), wall: UIColor(hex: 0xF4EBD6), roof: UIColor(hex: 0xE97B6B),
                             ambient: UIColor(hex: 0xFFFFFF), sun: UIColor(hex: 0xFFF6DC), ambientI: 850, sunI: 900, fog: skyColors(.afternoon).1, fogEnd: 700)
        case .sunset:
            p = WorldPalette(ground: UIColor(hex: 0xF0C8A0), park: UIColor(hex: 0xA6B86A), water: UIColor(hex: 0x9A86D8), road: UIColor(hex: 0xFFE4C4), wall: UIColor(hex: 0xE8B08F), roof: UIColor(hex: 0xC9677A),
                             ambient: UIColor(hex: 0xFFD0B0), sun: UIColor(hex: 0xFF9A55), ambientI: 750, sunI: 900, fog: skyColors(.sunset).1, fogEnd: 600)
        case .night:
            p = WorldPalette(ground: UIColor(hex: 0x27348B), park: UIColor(hex: 0x1F5A7A), water: UIColor(hex: 0x3A78D0), road: UIColor(hex: 0x6A74C8), wall: UIColor(hex: 0x3B4B9A), roof: UIColor(hex: 0x5666B8),
                             ambient: UIColor(hex: 0x8E9CFF), sun: UIColor(hex: 0x7F8CFF), ambientI: 900, sunI: 420, fog: skyColors(.night).1, fogEnd: 600)
        }
        let gray = UIColor(hex: weather == .snow ? 0xF2F4F8 : 0x8A929C)
        var t: CGFloat = 0
        switch weather {
        case .clear: t = 0
        case .cloudy: t = 0.15
        case .fog: t = 0.3; p.fogEnd = 220
        case .rain: t = 0.28; p.fogEnd = 380
        case .storm: t = 0.4; p.fogEnd = 320
        case .snow: t = 0.35; p.fogEnd = 420
        }
        if t > 0 {
            p.ground = mixc(p.ground, gray, t); p.park = mixc(p.park, gray, t); p.water = mixc(p.water, gray, t * 0.7)
            p.road = mixc(p.road, gray, t * 0.6); p.wall = mixc(p.wall, gray, t); p.roof = mixc(p.roof, gray, t)
            p.fog = mixc(p.fog, gray, t * 1.5)
            p.sunI *= 1 - t
        }
        return p
    }

    static func skyImage(_ period: TimeOfDay, _ weather: WeatherKind) -> UIImage {
        let size = CGSize(width: 256, height: 512)
        let (topC, botC0) = skyColors(period)
        let gray = UIColor(hex: period == .night ? 0x2A2F50 : 0x9AA3AD)
        let k: CGFloat = weather == .clear ? 0 : (weather == .cloudy ? 0.35 : 0.6)
        let top = mixc(topC, gray, k), bot = mixc(botC0, gray, k)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            let cg = ctx.cgContext
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [top.cgColor, bot.cgColor, bot.cgColor] as CFArray, locations: [0, 0.28, 1])!
            cg.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
            // luz do sol (ou lua) com halo suave
            let sunPos = CGPoint(x: size.width * 0.72, y: size.height * (period == .sunset ? 0.30 : 0.16))
            if weather == .clear || weather == .cloudy {
                let c = period == .night ? UIColor(hex: 0xDDE6FF) : (period == .sunset ? UIColor(hex: 0xFFC27A) : UIColor(hex: 0xFFF3C4))
                let halo = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [c.withAlphaComponent(0.85).cgColor, c.withAlphaComponent(0.25).cgColor, c.withAlphaComponent(0).cgColor] as CFArray, locations: [0, 0.2, 1])!
                cg.drawRadialGradient(halo, startCenter: sunPos, startRadius: 0, endCenter: sunPos, endRadius: period == .night ? 70 : 110, options: [])
                c.setFill()
                cg.fillEllipse(in: CGRect(x: sunPos.x - 14, y: sunPos.y - 14, width: 28, height: 28))
            }
            // nuvens macias
            let cloudC = period == .night ? UIColor(hex: 0x5A66B0) : (period == .sunset ? UIColor(hex: 0xFFD2B0) : .white)
            cloudC.withAlphaComponent(weather == .clear ? 0.35 : 0.6).setFill()
            for (cx, cy, s) in [(0.2, 0.2, 1.0), (0.55, 0.28, 1.3), (0.85, 0.12, 0.8), (0.35, 0.36, 0.9)] as [(CGFloat, CGFloat, CGFloat)] {
                for j in 0..<4 {
                    let w = (46 + CGFloat(j % 2) * 22) * s
                    cg.fillEllipse(in: CGRect(x: size.width * cx + CGFloat(j) * 26 * s - 50, y: size.height * cy - CGFloat(j % 3) * 7 * s, width: w, height: w * 0.42))
                }
            }
            if period == .night && weather == .clear {
                UIColor.white.setFill()
                for i in 0..<45 {
                    let s = Double(i) * 12.9898
                    let x = abs(sin(s) * 43758.5453).truncatingRemainder(dividingBy: 1) * size.width
                    let y = abs(sin(s * 1.7) * 24634.6345).truncatingRemainder(dividingBy: 1) * size.height * 0.2
                    cg.fillEllipse(in: CGRect(x: x, y: y, width: 2, height: 2))
                }
            }
        }
    }
}

#endif
