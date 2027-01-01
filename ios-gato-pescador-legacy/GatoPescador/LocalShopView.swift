// LEGACY_DISABLED: original SwiftUI/iOS18 implementation kept for reference. Not compiled in iOS 9 legacy target.
#if false
import SwiftUI

/// Loja local: itens raros que só existem nas lojas espalhadas pelo mapa.
struct LocalShopView: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let category: ShopCategory
    @State private var message: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    Image(systemName: category.icon).font(.system(size: 26, weight: .bold)).foregroundStyle(.white)
                        .frame(width: 60, height: 60)
                        .background(Circle().fill(Color(hex: category.color)))
                        .overlay(Circle().stroke(Theme.ink.opacity(0.25), lineWidth: 1))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(category.title).font(.system(size: 26, weight: .heavy))
                        Text("Loja local · itens raros").font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.muted)
                    }
                    Spacer(minLength: 0)
                }
                Label("\(store.wallet.coins) moedas", systemImage: "dollarsign.circle.fill")
                    .font(.system(size: 18, weight: .heavy)).monospacedDigit()
                    .padding(.horizontal, 14).padding(.vertical, 8).inkCard(radius: 16)
                ForEach(Gear.all.filter { $0.shops.contains(category) }) { card($0) }
                Button("Sair da loja") { SFX.play(.tap); dismiss() }.buttonStyle(InkButtonStyle(color: Theme.yellow, fg: Theme.ink))
            }
            .padding(20)
            .foregroundStyle(Theme.ink)
        }
        .background(Theme.cream.ignoresSafeArea())
        .alert("Loja", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(message ?? "") }
    }

    private func card(_ g: Gear) -> some View {
        let owned = store.wallet.owned.contains(g.id)
        let stock = store.wallet.baits[g.id] ?? 0
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: g.icon).font(.system(size: 22, weight: .bold))
                    .frame(width: 46, height: 46)
                    .background(Circle().fill(Theme.yellow))
                    .overlay(Circle().stroke(Theme.ink.opacity(0.25), lineWidth: 1))
                VStack(alignment: .leading, spacing: 3) {
                    Text(g.name).font(.system(size: 18, weight: .heavy))
                    Text(g.desc).font(.system(size: 14, weight: .medium)).foregroundStyle(Theme.muted)
                    if g.pack > 0 { Text("Você tem: \(stock)").font(.system(size: 12, weight: .heavy)).foregroundStyle(Theme.blue) }
                }
                Spacer(minLength: 0)
            }
            if g.pack == 0 && owned {
                Label("Já é seu · equipe na aba Loja", systemImage: "checkmark.circle.fill").font(.system(size: 14, weight: .bold))
            } else {
                Button(g.pack > 0 ? "\(g.pack) por \(g.price) moedas" : "\(g.price) moedas") {
                    if store.buy(g) { SFX.play(.newfish); message = "\(g.name) comprado e equipado!" }
                    else { message = "Moedas insuficientes. Pesque mais para juntar moedas." }
                }
                .buttonStyle(InkButtonStyle())
            }
        }
        .padding(14)
        .inkCard(radius: 20)
    }
}

#endif
