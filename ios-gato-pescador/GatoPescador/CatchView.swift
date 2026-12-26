import SwiftUI
import SceneKit

struct CatchView: View {
    let result: CatchResult
    let onOK: () -> Void
    @State private var appear = false
    @Environment(MusicPlayer.self) private var music

    var body: some View {
        let s = result.species
        ZStack {
            LinearGradient(colors: [result.period.skyTop, result.period.skyBottom], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            if result.period == .night { Color.black.opacity(0.25).ignoresSafeArea() }
            rays
            GeometryReader { geo in
            ScrollView {
            VStack(spacing: 16) {
                HStack(spacing: 8) {
                    if result.isNew { badge("NOVO!", Theme.red) }
                    badge(s.rarity.title, s.rarity.color)
                }
                .scaleEffect(appear ? 1 : 0.3)
                FishSceneView(scene: FishScenes.display(s))
                    .frame(height: 300)
                    .scaleEffect(appear ? 1 : 0.2)
                VStack(spacing: 10) {
                    Text(s.name).font(.system(size: 38, weight: .black, design: .rounded)).multilineTextAlignment(.center)
                    Text(s.desc).font(.system(size: 17, weight: .medium, design: .rounded)).multilineTextAlignment(.center).foregroundStyle(Theme.muted)
                    Text(result.lake.isCrack ? "Pescado numa rachadura do piso · \(result.period.title)" : "Pescado em: \(result.lake.name) · \(result.period.title) · \(result.weather.title)")
                        .font(.system(size: 13, weight: .bold, design: .rounded)).foregroundStyle(Theme.ink.opacity(0.7))
                }
                .padding(20).frame(maxWidth: .infinity).inkCard()
                Text("+\(result.xp) XP · +\(result.coins) moedas")
                    .font(.system(size: 17, weight: .heavy, design: .rounded))
                    .padding(.horizontal, 16).padding(.vertical, 8).inkCard(radius: 16)
                if let l = result.levelUp {
                    Text("Subiu para o nível \(l)!").font(.system(size: 20, weight: .black, design: .rounded))
                }
                if let c = result.cooldown {
                    Label("Este ponto de pesca vai descansar por \(Int(c / 60)) min", systemImage: "timer")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                }
                ForEach(result.missions) { m in
                    HStack(spacing: 10) {
                        Image(systemName: "flag.checkered").font(.system(size: 20, weight: .bold))
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Missão cumprida: \(m.title)").font(.system(size: 15, weight: .heavy, design: .rounded))
                            Text(m.auto ? "Prêmio: \(m.part)" : "Resgate o prêmio na aba Missões!").font(.system(size: 13, weight: .semibold, design: .rounded)).foregroundStyle(Theme.muted)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(12).background(RoundedRectangle(cornerRadius: 16).fill(Theme.yellow.opacity(0.5)))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.ink, lineWidth: 2.5))
                }
                Button("OK") { SFX.play(.tap); music.stopSpecial(); onOK() }.buttonStyle(InkButtonStyle())
            }
            .padding(20)
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity, minHeight: geo.size.height)
            }
            }
        }
        .onDisappear { music.stopSpecial() }
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.6)) { appear = true }
            SFX.play(.catchFish)
            if result.species.id == "melodia" { music.playSpecial("melodia_captura") }
            else if result.isNew { SFX.play(.newfish, after: 0.9) }
            if !result.missions.isEmpty { SFX.play(.mission, after: 2.2) }
        }
    }

    private func badge(_ t: String, _ c: Color) -> some View {
        Text(t).font(.system(size: 15, weight: .black, design: .rounded)).foregroundStyle(c == Theme.yellow ? Theme.ink : .white)
            .padding(.horizontal, 14).padding(.vertical, 6)
            .background(Capsule().fill(c)).overlay(Capsule().stroke(Theme.ink, lineWidth: 3))
    }

    private var rays: some View {
        TimelineView(.animation) { tl in
            Canvas { ctx, size in
                let t = tl.date.timeIntervalSinceReferenceDate * 0.15
                let c = CGPoint(x: size.width / 2, y: size.height * 0.33)
                for i in 0..<14 {
                    let a = t + Double(i) * .pi / 7
                    var p = Path()
                    p.move(to: c)
                    p.addLine(to: CGPoint(x: c.x + cos(a) * 900, y: c.y + sin(a) * 900))
                    p.addLine(to: CGPoint(x: c.x + cos(a + 0.12) * 900, y: c.y + sin(a + 0.12) * 900))
                    p.closeSubpath()
                    ctx.fill(p, with: .color(.white.opacity(0.18)))
                }
            }
        }
        .ignoresSafeArea()
    }
}
