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
    static let cream = Color(hex: 0xFFF6E6)
    static let ink = Color(hex: 0x1B1B1F)
    static let muted = Color(hex: 0x6B6470)
    static let blue = Color(hex: 0x13A4F0)
    static let water = Color(hex: 0x3FC6E8)
    static let yellow = Color(hex: 0xF5C84B)
    static let purple = Color(hex: 0xB445C4)
    static let red = Color(hex: 0xED1C24)
}

struct InkCard: ViewModifier {
    var radius: CGFloat = 24
    func body(content: Content) -> some View {
        content
            .background(RoundedRectangle(cornerRadius: radius).fill(Theme.cream))
            .overlay(RoundedRectangle(cornerRadius: radius).stroke(Theme.ink, lineWidth: 3))
            .background(RoundedRectangle(cornerRadius: radius).fill(Theme.ink).offset(x: 3, y: 5))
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
            .font(.system(size: 20, weight: .heavy, design: .rounded))
            .foregroundStyle(fg)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(RoundedRectangle(cornerRadius: 22).fill(color))
            .overlay(RoundedRectangle(cornerRadius: 22).stroke(Theme.ink, lineWidth: 3))
            .background(RoundedRectangle(cornerRadius: 22).fill(Theme.ink).offset(y: configuration.isPressed ? 1 : 5))
            .offset(y: configuration.isPressed ? 4 : 0)
            .animation(.snappy(duration: 0.12), value: configuration.isPressed)
            .sensoryFeedback(.impact, trigger: configuration.isPressed)
    }
}
