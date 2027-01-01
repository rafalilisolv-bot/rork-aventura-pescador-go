// LEGACY_DISABLED: original SwiftUI/iOS18 implementation kept for reference. Not compiled in iOS 9 legacy target.
#if false
import SwiftUI

struct ShopView: View {
    @Environment(GameStore.self) private var store
    @Environment(PurchaseService.self) private var iap
    @State private var kind: GearKind = .rod
    @State private var message: String?
    @State private var showPrivacy = false
    @State private var showOdds = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("Loja do Gato").font(.system(size: 34, weight: .heavy))
                    Spacer()
                    Label("\(store.wallet.coins)", systemImage: "dollarsign.circle.fill")
                        .font(.system(size: 18, weight: .heavy)).monospacedDigit()
                        .padding(.horizontal, 14).padding(.vertical, 8).inkCard(radius: 16)
                }
                Text("Itens comuns. Os raros ficam nas lojas locais: ande pelo mapa e procure as plaquinhas.")
                    .font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.muted)
                LevelBar()
                Picker("Tipo", selection: $kind) {
                    ForEach(GearKind.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                Button { showOdds = true } label: {
                    Label("Chances de cada raridade", systemImage: "percent")
                }
                .buttonStyle(InkButtonStyle())
                ForEach(Gear.all.filter { g in g.kind == kind && (g.shops.isEmpty || store.wallet.owned.contains(g.id) || (store.wallet.baits[g.id] ?? 0) > 0) }) { card($0) }
                coinsSection
            }
            .padding(20)
            .foregroundStyle(Theme.ink)
        }
        .background(Theme.cream.ignoresSafeArea())
        .task { await iap.load() }
        .alert("Loja", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(message ?? "") }
        .sheet(isPresented: $showPrivacy) { PrivacyView() }
        .sheet(isPresented: $showOdds) { OddsView() }
    }

    private func card(_ g: Gear) -> some View {
        let owned = store.wallet.owned.contains(g.id)
        let stock = store.wallet.baits[g.id] ?? 0
        let equipped = [store.wallet.rod, store.wallet.line, store.wallet.bait].contains(g.id)
        let locked = store.level < g.level
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: g.icon).font(.system(size: 20, weight: .bold))
                    .frame(width: 46, height: 46)
                    .background(Circle().fill(g.premium ? Theme.purple.opacity(0.4) : Theme.yellow))
                    .overlay(Circle().stroke(Theme.ink.opacity(0.25), lineWidth: 1))
                VStack(alignment: .leading, spacing: 3) {
                    Text(g.name).font(.system(size: 18, weight: .heavy))
                    Text(g.desc).font(.system(size: 14, weight: .medium)).foregroundStyle(Theme.muted)
                    Text(effects(g)).font(.system(size: 12, weight: .bold))
                    if g.pack > 0 { Text("Você tem: \(stock)").font(.system(size: 12, weight: .heavy)).foregroundStyle(Theme.blue) }
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 10) {
                if locked {
                    Label("Libera no nível \(g.level)", systemImage: "lock.fill").font(.system(size: 14, weight: .bold)).foregroundStyle(Theme.muted)
                } else {
                    if g.premium && !owned {
                        Button(iap.price(PurchaseService.captainRod).map { "Comprar · \($0)" } ?? "Comprar") { buy(PurchaseService.captainRod) }
                            .buttonStyle(InkButtonStyle(color: Theme.purple))
                    }
                    if g.shops.isEmpty && (g.pack > 0 || (!owned && !g.premium)) {
                        Button(g.pack > 0 ? "\(g.pack) por \(g.price) moedas" : "\(g.price) moedas") {
                            if store.buy(g) { SFX.play(.newfish) } else { message = "Moedas insuficientes. Pesque mais ou pegue um pacote abaixo." }
                        }
                        .buttonStyle(InkButtonStyle(color: Theme.yellow, fg: Theme.ink))
                    }
                    if equipped {
                        Label("Equipado", systemImage: "checkmark.circle.fill").font(.system(size: 15, weight: .heavy))
                            .foregroundStyle(Theme.blue).frame(maxWidth: .infinity)
                    } else if (g.pack > 0 && stock > 0) || (g.pack == 0 && owned) {
                        Button("Equipar") { SFX.play(.select); store.equip(g) }.buttonStyle(InkButtonStyle())
                    }
                }
            }
        }
        .padding(14)
        .inkCard(radius: 20)
    }

    private func effects(_ g: Gear) -> String {
        var p: [String] = []
        if g.rare != 1 { p.append("Raros \(pct(g.rare - 1))") }
        if g.escape > 0 { p.append("Fuga +\(Int(g.escape * 100))%") }
        if g.guardFactor != 1 { p.append("Fuga \(pct(g.guardFactor - 1))") }
        if g.coins != 1 { p.append("Moedas \(pct(g.coins - 1))") }
        if g.xp != 1 { p.append("XP \(pct(g.xp - 1))") }
        if g.castTime != 0 { p.append(g.castTime < 0 ? "Lance rápido" : "Lance lento") }
        return p.isEmpty ? "Sem bônus" : p.joined(separator: " · ")
    }
    private func pct(_ v: Double) -> String { "\(v > 0 ? "+" : "")\(Int((v * 100).rounded()))%" }

    private var coinsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Pacotes de moedas").font(.system(size: 22, weight: .heavy)).padding(.top, 8)
            ForEach(PurchaseService.coinPacks, id: \.id) { pack in
                Button { buy(pack.id) } label: {
                    HStack {
                        Label("\(pack.coins) moedas", systemImage: "dollarsign.circle.fill")
                        Spacer()
                        Text(iap.price(pack.id) ?? "Comprar")
                    }
                    .padding(.horizontal, 18)
                }
                .buttonStyle(InkButtonStyle(color: Theme.blue))
                .disabled(iap.busy)
            }
            HStack {
                Button("Restaurar compras") {
                    Task { message = await iap.restore(store: store) }
                }
                Spacer()
                Link("Termos de Uso", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                Spacer()
                Button("Privacidade") { showPrivacy = true }
            }
            .font(.system(size: 13, weight: .bold))
        }
    }

    private func buy(_ id: String) {
        Task { if let m = await iap.purchase(id, store: store) { message = m } }
    }
}

struct LevelBar: View {
    @Environment(GameStore.self) private var store
    var body: some View {
        let l = store.level, base = Leveling.need(l), next = Leveling.need(l + 1)
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Nível \(l)").font(.system(size: 17, weight: .heavy))
                Spacer()
                Text("\(store.wallet.xp - base)/\(next - base) XP").font(.system(size: 13, weight: .bold)).monospacedDigit().foregroundStyle(Theme.muted)
            }
            ProgressView(value: Double(store.wallet.xp - base), total: Double(next - base)).tint(Theme.purple)
            Text("Espera por lago neste nível: \(Int(Leveling.cooldown(level: l) / 60)) min a cada \(Leveling.catchesPerLake) peixes")
                .font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.muted)
        }
        .padding(14).inkCard(radius: 18)
    }
}

struct PrivacyView: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Privacidade").font(.system(size: 30, weight: .black))
                Text("Sua localização é usada para mostrar o mapa, os lagos e o clima perto de você. Para isso, coordenadas aproximadas são enviadas aos serviços de mapa (OpenFreeMap) e de clima (Open-Meteo).")
                Text("Você pode jogar sem conta: o progresso fica só neste aparelho. Se entrar com Apple ou Google, guardamos o identificador da conta, o e-mail, seu apelido e o progresso (coleção, moedas, itens e níveis) no servidor do jogo. Game Center recebe placares e conquistas, se você estiver conectado.")
                Text("Na Comunidade, textos e imagens que você publica ficam visíveis a outros jogadores e são analisados por uma IA (Google, via Vercel AI Gateway) antes de aparecer. Você pode denunciar, bloquear e apagar. Proibido conteúdo sexual, violento, de ódio, bullying, golpes, links e dados pessoais.")
                Text("Excluir a conta, em Comunidade > Conta, apaga seus dados do jogo. Suporte: rafalilisolv@icloud.com")
                Text("Compras são processadas pela Apple e validadas pelo RevenueCat, que recebe o identificador da sua conta e os dados da compra.")
                Button("Fechar") { dismiss() }.buttonStyle(InkButtonStyle())
            }
            .font(.system(size: 16, weight: .medium))
            .padding(24).foregroundStyle(Theme.ink)
        }
        .background(Theme.cream.ignoresSafeArea())
    }
}

/// Chances de sorteio com o equipamento atual (exigência da App Store para itens aleatórios).
struct OddsView: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Chances").font(.system(size: 30, weight: .black))
                Text("Chance de cada raridade aparecer no sorteio, com o equipamento que você está usando. Vara, linha e isca mudam estes valores.")
                ForEach([TimeOfDay.morning, .afternoon, .sunset, .night], id: \.rawValue) { period in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(period.title).font(.system(size: 18, weight: .heavy))
                        ForEach(odds(period), id: \.rarity.rawValue) { row in
                            HStack {
                                Text(row.rarity.title)
                                Spacer()
                                Text(row.chance, format: .percent.precision(.fractionLength(1))).monospacedDigit()
                            }
                        }
                    }
                }
                Text("Chance de o peixe fugir com o equipamento atual: \(store.loadout.escape, format: .percent.precision(.fractionLength(0))). Peixes de missão podem ter prioridade em horários ou climas especiais.")
                Button("Fechar") { dismiss() }.buttonStyle(InkButtonStyle())
            }
            .font(.system(size: 15, weight: .medium))
            .padding(24)
            .foregroundStyle(Theme.ink)
        }
        .background(Theme.cream.ignoresSafeArea())
    }

    private func odds(_ period: TimeOfDay) -> [(rarity: Rarity, chance: Double)] {
        let boost = store.loadout.rare
        var weights: [Rarity: Double] = [:]
        for s in FishSpecies.all where store.canAppear(s, in: period) {
            weights[s.rarity, default: 0] += Double(s.rarity.weight) * (s.rarity == .common ? 1 : boost)
        }
        let total = weights.values.reduce(0, +)
        return weights.sorted { $0.key.rawValue < $1.key.rawValue }.map { ($0.key, $0.value / total) }
    }
}

#endif
