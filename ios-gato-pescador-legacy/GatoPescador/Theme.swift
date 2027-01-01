import UIKit

extension UIColor {
    convenience init(hex: UInt) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

enum Theme {
    static let creamUI = UIColor(hex: 0xF2F0EB)
    static let inkUI = UIColor(hex: 0x14222C)
    static let mutedUI = UIColor(hex: 0x56666F)
    static let blueUI = UIColor(hex: 0x1C6E8C)
    static let waterUI = UIColor(hex: 0x2F9DB5)
    static let yellowUI = UIColor(hex: 0xE2A93B)
    static let purpleUI = UIColor(hex: 0x6B4A8E)
    static let redUI = UIColor(hex: 0xB93A36)
}
