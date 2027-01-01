// LEGACY_DISABLED: original SwiftUI/iOS18 implementation kept for reference. Not compiled in iOS 9 legacy target.
#if false
import SwiftUI

/// Conversa do Gato Pescador na primeira abertura.
struct TutorialView: View {
    let onDone: () -> Void
    @State private var step = 0
    @State private var shown = 0

    private let lines: [(String, String)] = [
        ("hand.wave.fill", "Eu sou o Gato Pescador. Há espécies neste mundo que poucos já viram. Vou mostrar como encontrá-las."),
        ("map.fill", "Os lagos aparecem no mapa, perto de você de verdade. Chegue a até 3 km de um deles e toque em \"Pescar\"."),
        ("figure.fishing", "No lago, toque em \"Sortear peixe\". Eu lanço a linha, e o resto depende do seu equipamento."),
        ("sunrise.fill", "Cada horário tem peixes diferentes. A chuva e certas horas escondem surpresas..."),
        ("bag.fill", "Peixes rendem moedas. Na Loja você pega varas, linhas e iscas. Cuidado: algumas ajudam, outras complicam!"),
        ("timer", "Depois de 3 peixes no mesmo lago, ele precisa descansar. Quanto maior o seu nível, maior a espera. Que tal visitar outro lago?"),
        ("flag.checkered", "Missões liberam espécies novas. Na Comunidade, troque estratégias com outros pescadores. Boa pesca."),
    ]

    private var text: String { lines[step].1 }

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button("Pular") { onDone() }
                        .font(.system(size: 15, weight: .heavy)).foregroundStyle(.white).padding()
                }
                Spacer(minLength: 0)
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Label("Gato Pescador", systemImage: lines[step].0)
                            .font(.system(size: 15, weight: .black)).foregroundStyle(Theme.blue)
                        Spacer()
                        Text("\(step + 1)/\(lines.count)").font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.muted)
                    }
                    ZStack(alignment: .topLeading) {
                        Text(text).hidden()
                        Text(String(text.prefix(shown))).accessibilityLabel(text)
                    }
                    .font(.system(size: 19, weight: .semibold))
                    Button(step == lines.count - 1 ? "Começar" : "Continuar") { advance() }
                        .buttonStyle(InkButtonStyle())
                }
                .padding(18).inkCard()
                .foregroundStyle(Theme.ink)
            }
            .padding(16)
        }
        .task(id: step) {
            shown = 0
            while shown < text.count {
                try? await Task.sleep(for: .milliseconds(18))
                if Task.isCancelled { return }
                shown += 1
            }
        }
    }

    private func advance() {
        SFX.play(.tap)
        if shown < text.count { shown = text.count; return }
        if step == lines.count - 1 { onDone() } else { withAnimation(.spring) { step += 1; shown = 0 } }
    }
}

#endif
