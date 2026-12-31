import SwiftUI
import UIKit

extension Color {
    init(hex: UInt, opacity: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255, opacity: opacity)
    }
}

extension UIColor {
    convenience init(hex: UInt) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

enum Theme {
    static let cream = Color(hex: 0xF2F0EB)
    static let ink = Color(hex: 0x14222C)
    static let muted = Color(hex: 0x56666F)
    static let blue = Color(hex: 0x1C6E8C)
    static let water = Color(hex: 0x2F9DB5)
    static let yellow = Color(hex: 0xE2A93B)
    static let purple = Color(hex: 0x6B4A8E)
    static let red = Color(hex: 0xB93A36)
}

struct InkCard: ViewModifier {
    var radius: CGFloat = 24
    func body(content: Content) -> some View {
        content
            .background(RoundedRectangle(cornerRadius: radius).fill(Theme.cream))
            .overlay(RoundedRectangle(cornerRadius: radius).stroke(Theme.ink.opacity(0.14), lineWidth: 1))
            .shadow(color: Theme.ink.opacity(0.12), radius: 10, y: 4)
    }
}

extension View {
    func inkCard(radius: CGFloat = 24) -> some View { modifier(InkCard(radius: radius)) }
}

struct InkButtonStyle: ButtonStyle {
    var color: Color = Theme.blue
    var fg: Color = .white
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 18, weight: .semibold))
            .foregroundStyle(fg)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(RoundedRectangle(cornerRadius: 14).fill(color))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.snappy(duration: 0.12), value: configuration.isPressed)
            .sensoryFeedback(.impact, trigger: configuration.isPressed)
    }
}
