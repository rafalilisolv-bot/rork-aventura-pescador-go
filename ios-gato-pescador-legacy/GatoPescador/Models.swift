import Foundation
import CoreLocation
import UIKit

enum TimeOfDay: String, CaseIterable, Identifiable {
    case morning, afternoon, sunset, night
    var id: String { rawValue }

    static func at(_ date: Date) -> TimeOfDay {
        let h = Calendar.current.component(.hour, from: date)
        switch h {
        case 6...11: return .morning
        case 12...16: return .afternoon
        case 17...18: return .sunset
        default: return .night
        }
    }
    var title: String {
        switch self {
        case .morning: "Manhã"
        case .afternoon: "Tarde"
        case .sunset: "Pôr do sol"
        case .night: "Noite"
        }
    }
    var symbol: String {
        switch self {
        case .morning: "sunrise.fill"
        case .afternoon: "sun.max.fill"
        case .sunset: "sunset.fill"
        case .night: "moon.stars.fill"
        }
    }
    var skyTop: UIColor {
        switch self {
        case .morning: UIColor(hex: 0x7CC8F5)
        case .afternoon: UIColor(hex: 0x4BB3F0)
        case .sunset: UIColor(hex: 0x7A5CC2)
        case .night: UIColor(hex: 0x0E1330)
        }
    }
    var skyBottom: UIColor {
        switch self {
        case .morning: UIColor(hex: 0xFFE9B8)
        case .afternoon: UIColor(hex: 0xBFE8FF)
        case .sunset: UIColor(hex: 0xFFB36B)
        case .night: UIColor(hex: 0x2A2F6B)
        }
    }
    var tint: UIColor {
        switch self {
        case .morning: UIColor(hex: 0xFFE7B0)
        case .afternoon: return .white
        case .sunset: UIColor(hex: 0xFF9A55)
        case .night: UIColor(hex: 0x1A2470)
        }
    }
    var tintOpacity: Double {
        switch self {
        case .morning: 0.35
        case .afternoon: 0.0
        case .sunset: 0.55
        case .night: 0.8
        }
    }
}

enum WeatherKind: String {
    case clear, cloudy, fog, rain, snow, storm
    static func from(code: Int) -> WeatherKind {
        switch code {
        case 0, 1: return .clear
        case 2, 3: return .cloudy
        case 45, 48: return .fog
        case 51...67, 80...82: return .rain
        case 71...77, 85, 86: return .snow
        case 95...99: return .storm
        default: return .cloudy
        }
    }
    var title: String {
        switch self {
        case .clear: "Céu limpo"
        case .cloudy: "Nublado"
        case .fog: "Neblina"
        case .rain: "Chuva"
        case .snow: "Neve"
        case .storm: "Tempestade"
        }
    }
}

enum Rarity: Int {
    case common, rare, epic, legendary, special
    var title: String {
        switch self {
        case .common: "Comum"
        case .rare: "Raro"
        case .epic: "Épico"
        case .legendary: "Lendário"
        case .special: "Especial"
        }
    }
    var color: UIColor {
        switch self {
        case .common: return UIColor(hex: 0xE2A93B)
        case .rare: return UIColor(hex: 0x6B4A8E)
        case .epic: return UIColor(hex: 0xFF7A2F)
        case .legendary: return UIColor(hex: 0xFF4F9A)
        case .special: return UIColor(hex: 0x4F5BE8)
        }
    }
    var weight: Int {
        switch self {
        case .common: 60
        case .rare: 25
        case .epic: 10
        case .legendary: 3
        case .special: 6
        }
    }
}

struct Lake: Identifiable, Hashable {
    let id: String
    let name: String
    let coordinate: CLLocationCoordinate2D
    static func == (a: Lake, b: Lake) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }
    func distance(from c: CLLocationCoordinate2D) -> Double {
        CLLocation(latitude: c.latitude, longitude: c.longitude)
            .distance(from: CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude))
    }
}

enum LakeGenerator {
    static let names = ["Lago Azul", "Lago das Garças", "Lagoa do Sapo", "Lago Dourado", "Lagoa Espelho", "Lago da Lua", "Lagoa Bem-te-vi",
                        "Lago Sereno", "Lagoa do Pescador", "Lago das Nuvens", "Lagoa Verde", "Lago Pirilampo", "Lagoa Mansa", "Lago Cristal"]
    static let radius = 3000.0

    private static func mix(_ x: Int, _ y: Int, _ salt: UInt64) -> UInt64 {
        var h: UInt64 = 1469598103934665603 &+ salt
        for v in [UInt64(bitPattern: Int64(x)), UInt64(bitPattern: Int64(y))] {
            h ^= v
            h = h &* 1099511628211
            h ^= h >> 29
        }
        h ^= h >> 32
        h = h &* 0x9E3779B97F4A7C15
        h ^= h >> 29
        return h
    }

    /// Lagos determinísticos: o mesmo lugar do mundo sempre tem os mesmos lagos.
    static func lakes(around c: CLLocationCoordinate2D, within maxDistance: Double = 7000) -> [Lake] {
        let cell = 0.015
        let cy = Int(floor(c.latitude / cell))
        var result: [Lake] = []
        for dy in -5...5 {
            let y = cy + dy
            let rowLat = (Double(y) + 0.5) * cell
            let lonCell = cell / max(0.2, cos(rowLat * .pi / 180))
            let cx = Int(floor(c.longitude / lonCell))
            for dx in -5...5 {
                let x = cx + dx
                let h = mix(x, y, 1)
                guard h % 100 < 55 else { continue }
                let fx = 0.15 + 0.7 * Double(mix(x, y, 2) % 1000) / 1000
                let fy = 0.15 + 0.7 * Double(mix(x, y, 3) % 1000) / 1000
                let coord = CLLocationCoordinate2D(latitude: (Double(y) + fy) * cell, longitude: (Double(x) + fx) * lonCell)
                let lake = Lake(id: "\(x)_\(y)_\(Int(lonCell * 1e6))", name: names[Int(mix(x, y, 4) % UInt64(names.count))], coordinate: coord)
                if lake.distance(from: c) <= maxDistance { result.append(lake) }
            }
        }
        return result
    }
}

func formatDistance(_ m: Double) -> String {
    if m < 1000 { return "\(Int(m.rounded())) m" }
    return String(format: "%.1f km", m / 1000).replacingOccurrences(of: ".", with: ",")
}
