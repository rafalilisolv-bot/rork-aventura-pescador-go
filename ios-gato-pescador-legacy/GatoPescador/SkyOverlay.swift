// LEGACY_DISABLED: original SwiftUI/iOS18 implementation kept for reference. Not compiled in iOS 9 legacy target.
#if false
import SwiftUI

struct SkyOverlay: View {
    let period: TimeOfDay
    let weather: WeatherKind
    var holiday: Holiday? = nil

    var body: some View {
        ZStack {
            if weather == .fog { Rectangle().fill(Color.white.opacity(0.18)) }
            if weather != .clear && weather != .fog { clouds }
            if weather == .rain || weather == .storm { rain }
            if weather == .snow || holiday == .christmas { snow }
            if holiday == .christmas { lights }
            if holiday == .newYear { fireworks }
            if holiday == .easter { petals }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .animation(.easeInOut(duration: 1.2), value: period)
    }

    private var stars: some View {
        Canvas { ctx, size in
            for i in 0..<40 {
                let s = Double(i) * 12.9898
                let x = abs(sin(s) * 43758.5453).truncatingRemainder(dividingBy: 1) * size.width
                let y = abs(sin(s * 1.7) * 24634.6345).truncatingRemainder(dividingBy: 1) * 170
                ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 2.5, height: 2.5)), with: .color(.white.opacity(0.85)))
            }
        }
    }

    private var clouds: some View {
        TimelineView(.animation) { tl in
            Canvas { ctx, size in
                let t = tl.date.timeIntervalSinceReferenceDate
                ctx.addFilter(.blur(radius: 10))
                let tone: Color = (weather == .rain || weather == .storm) ? Color(white: 0.45, opacity: 0.8) : .white.opacity(period == .night ? 0.25 : 0.85)
                for i in 0..<4 {
                    let x = (t * (6 + Double(i) * 2) + Double(i) * 140).truncatingRemainder(dividingBy: Double(size.width) + 240) - 120
                    let y = 30.0 + Double(i) * 28
                    ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 130, height: 36)), with: .color(tone))
                    ctx.fill(Path(ellipseIn: CGRect(x: x + 30, y: y - 16, width: 80, height: 40)), with: .color(tone))
                }
            }
        }
    }

    private var rain: some View {
        TimelineView(.animation) { tl in
            Canvas { ctx, size in
                let t = tl.date.timeIntervalSinceReferenceDate
                for i in 0..<110 {
                    let seed = Double(i) * 7.13
                    let x = (seed * 53).truncatingRemainder(dividingBy: Double(size.width))
                    let speed = 600 + (seed * 13).truncatingRemainder(dividingBy: 300)
                    let y = (t * speed + seed * 91).truncatingRemainder(dividingBy: Double(size.height) + 40) - 20
                    var p = Path()
                    p.move(to: CGPoint(x: x, y: y))
                    p.addLine(to: CGPoint(x: x - 4, y: y + 16))
                    ctx.stroke(p, with: .color(.white.opacity(0.6)), lineWidth: 1.5)
                }
            }
        }
    }

    private var lights: some View {
        TimelineView(.periodic(from: .now, by: 0.6)) { tl in
            Canvas { ctx, size in
                let step = Int(tl.date.timeIntervalSinceReferenceDate / 0.6)
                let colors: [Color] = [.red, .yellow, .green, .cyan]
                var wire = Path()
                wire.move(to: CGPoint(x: 0, y: 0))
                for x in stride(from: 0, through: size.width + 30, by: 30) {
                    let y = 4 + abs(sin(x / 60)) * 12
                    wire.addLine(to: CGPoint(x: x, y: y))
                    let color = colors[(Int(x / 30) + step) % colors.count]
                    let bulb = CGRect(x: x - 4, y: y, width: 8, height: 11)
                    ctx.fill(Path(ellipseIn: bulb.insetBy(dx: -4, dy: -4)), with: .color(color.opacity(0.25)))
                    ctx.fill(Path(ellipseIn: bulb), with: .color(color))
                }
                ctx.stroke(wire, with: .color(.black.opacity(0.5)), lineWidth: 1.5)
            }
        }
    }

    private var fireworks: some View {
        TimelineView(.animation) { tl in
            Canvas { ctx, size in
                let t = tl.date.timeIntervalSinceReferenceDate
                let colors: [Color] = [.yellow, .pink, .cyan, .white, .orange]
                for i in 0..<4 {
                    let time = t / 2.2 + Double(i) * 0.27
                    let burst = Int(time)
                    let p = time - Double(burst)
                    let seed = Double(burst % 997 * 4 + i)
                    let cx = (seed * 131.7).truncatingRemainder(dividingBy: Double(size.width))
                    let cy = 90 + (seed * 57.3).truncatingRemainder(dividingBy: Double(size.height) * 0.35)
                    let color = colors[Int(seed) % colors.count].opacity(1 - p)
                    for spark in 0..<22 {
                        let angle = Double(spark) / 22 * .pi * 2
                        let radius = 80 * (1 - pow(1 - p, 3))
                        let dot = CGRect(x: cx + cos(angle) * radius, y: cy + sin(angle) * radius + 40 * p * p, width: 4, height: 4)
                        ctx.fill(Path(ellipseIn: dot), with: .color(color))
                    }
                }
            }
        }
    }

    private var petals: some View {
        TimelineView(.animation) { tl in
            Canvas { ctx, size in
                let t = tl.date.timeIntervalSinceReferenceDate
                let colors: [Color] = [.pink, .yellow, .mint, .white]
                for i in 0..<40 {
                    let seed = Double(i) * 6.17
                    let x = (seed * 61).truncatingRemainder(dividingBy: Double(size.width)) + sin(t + seed) * 24
                    let y = (t * 40 + seed * 79).truncatingRemainder(dividingBy: Double(size.height) + 20) - 10
                    ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 8, height: 11)), with: .color(colors[i % 4].opacity(0.85)))
                }
            }
        }
    }

    private var snow: some View {
        TimelineView(.animation) { tl in
            Canvas { ctx, size in
                let t = tl.date.timeIntervalSinceReferenceDate
                for i in 0..<70 {
                    let seed = Double(i) * 5.31
                    let x = (seed * 47).truncatingRemainder(dividingBy: Double(size.width)) + sin(t + seed) * 12
                    let y = (t * 70 + seed * 53).truncatingRemainder(dividingBy: Double(size.height) + 20) - 10
                    ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 5, height: 5)), with: .color(.white.opacity(0.9)))
                }
            }
        }
    }
}

#endif
