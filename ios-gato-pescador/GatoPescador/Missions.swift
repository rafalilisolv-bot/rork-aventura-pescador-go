import SwiftUI

enum MissionMetric {
    case total, period(TimeOfDay), rareOrBetter, lakes, species, streak, flag
}

struct Mission: Identifiable {
    let id: String
    let title: String
    let desc: String
    let icon: String
    let metric: MissionMetric
    let goal: Int
    let part: String        // nome do prêmio
    var auto = false        // prêmio entregue na hora (peixe especial)

    var species: [FishSpecies] { FishSpecies.all.filter { $0.mission == id } }

    static let all: [Mission] = [
        Mission(id: "m_catch5", title: "Primeiros passos", desc: "Pesque 5 peixes.", icon: "fish.fill", metric: .total, goal: 5, part: "Bestiário · Parte 1: Riacho"),
        Mission(id: "m_morning5", title: "Madrugador", desc: "Pesque 5 peixes de manhã (6h às 11h).", icon: "sunrise.fill", metric: .period(.morning), goal: 5, part: "Bestiário · Parte: Alvorada"),
        Mission(id: "m_catch20", title: "Pescador dedicado", desc: "Pesque no mínimo 20 peixes.", icon: "figure.fishing", metric: .total, goal: 20, part: "Bestiário · Parte 2: Águas Profundas"),
        Mission(id: "m_night5", title: "Coruja do lago", desc: "Pesque 5 peixes à noite (19h às 5h).", icon: "moon.stars.fill", metric: .period(.night), goal: 5, part: "Bestiário · Parte: Noturnos"),
        Mission(id: "m_1830", title: "Hora da canção", desc: "Pesque às 18:30 (até 18:32) com a Isca Nota Musical ou Coração, vendidas nas lojas locais do mapa.", icon: "music.note", metric: .flag, goal: 1, part: "Peixe Melodia", auto: true),
        Mission(id: "m_rain", title: "Dia de chuva", desc: "Pesque enquanto estiver chovendo no seu lugar.", icon: "cloud.rain.fill", metric: .flag, goal: 1, part: "Peixe Chuvisco", auto: true),
        Mission(id: "m_lakes3", title: "Explorador de lagos", desc: "Pesque em 3 lagos diferentes.", icon: "map.fill", metric: .lakes, goal: 3, part: "Bestiário · Viajante"),
        Mission(id: "m_rare3", title: "Caçador de raridades", desc: "Pesque 3 peixes raros ou melhores.", icon: "sparkles", metric: .rareOrBetter, goal: 3, part: "Bestiário · Piratas"),
        Mission(id: "m_streak3", title: "De volta ao lago", desc: "Jogue 3 dias seguidos.", icon: "calendar", metric: .streak, goal: 3, part: "Peixe Calendário"),
        Mission(id: "m_species10", title: "Colecionador", desc: "Descubra 10 espécies diferentes.", icon: "books.vertical.fill", metric: .species, goal: 10, part: "Peixe Troféu"),
        Mission(id: "m_catch50", title: "Mestre pescador", desc: "Pesque 50 peixes.", icon: "trophy.fill", metric: .total, goal: 50, part: "Bestiário · Parte 3: Recifes Encantados"),
        Mission(id: "m_catch100", title: "Lenda do lago", desc: "Pesque 100 peixes.", icon: "crown.fill", metric: .total, goal: 100, part: "Bestiário · Parte 4: Lendas"),
    ]
}

nonisolated struct Progress: Codable {
    var total = 0
    var periods: [String: Int] = [:]
    var rare = 0
    var lakes: [String] = []
    var days: [String] = []
    var claimed: [String] = []
    var flags: [String] = []
}

struct CatchOutcome {
    var isNew: Bool
    var completed: [Mission]
    var coins = 0
    var xp = 0
    var levelUp: Int? = nil
    var cooldown: TimeInterval? = nil
}

@Observable
final class GameStore {
    var counts: [String: Int] = [:]
    var progress = Progress()
    var wallet = Wallet()
    private let wkey = "wallet_v1"
    @ObservationIgnored var onChange: (() -> Void)?
    private let key = "fish_counts_v1"
    private let pkey = "progress_v1"

    init() {
        if let d = UserDefaults.standard.data(forKey: key), let c = try? JSONDecoder().decode([String: Int].self, from: d) { counts = c }
        if let d = UserDefaults.standard.data(forKey: pkey), let p = try? JSONDecoder().decode(Progress.self, from: d) { progress = p }
        else { progress.total = counts.values.reduce(0, +) }
        if let d = UserDefaults.standard.data(forKey: wkey), let w = try? JSONDecoder().decode(Wallet.self, from: d) { wallet = w }
        else {
            wallet.xp = FishSpecies.all.reduce(0) { $0 + (counts[$1.id] ?? 0) * $1.rarity.xp }
        }
        touchDay()
        if RorkScreenshotMode.scenario == "app-store" { seedDemo() }
    }

    /// Dados de exemplo para as capturas da App Store (só em build de simulador).
    private func seedDemo() {
        let ids = ["pessego", "por_do_sol", "lanterna", "bolhudo", "sapeca", "rosinha", "tomate", "orvalho", "fogo", "dourado", "lua", "arcoiris", "girino", "pulinho", "baiacu", "algodao"]
        counts = Dictionary(uniqueKeysWithValues: ids.map { ($0, 2) })
        progress = Progress(total: 32, periods: ["morning": 6, "night": 3], rare: 9, lakes: ["a", "b", "c"], days: progress.days, claimed: ["m_catch5"], flags: [])
        wallet = Wallet()
        wallet.coins = 1240
        wallet.xp = Leveling.need(6) + 40
    }

    // MARK: Níveis, loja e espera
    var level: Int { Leveling.level(xp: wallet.xp) }
    var loadout: Loadout {
        let bait = Gear.get(wallet.bait)
        let usable = bait.pack == 0 || (wallet.baits[bait.id] ?? 0) > 0
        return Loadout(rod: Gear.get(wallet.rod), line: Gear.get(wallet.line), bait: usable ? bait : Gear.get("bait_pao"))
    }
    func wait(_ lake: Lake, now: Date = .now) -> TimeInterval {
        max(0, wallet.lakeUntil[lake.id]?.timeIntervalSince(now) ?? 0)
    }
    func caughtHere(_ lake: Lake) -> Int { wallet.lakeCount[lake.id] ?? 0 }

    func buy(_ g: Gear) -> Bool {
        guard !g.premium, level >= g.level, wallet.coins >= g.price else { return false }
        wallet.coins -= g.price
        if g.pack > 0 { wallet.baits[g.id, default: 0] += g.pack }
        else if !wallet.owned.contains(g.id) { wallet.owned.append(g.id) }
        equip(g)
        return true
    }
    func equip(_ g: Gear) {
        switch g.kind {
        case .rod: wallet.rod = g.id
        case .line: wallet.line = g.id
        case .bait: wallet.bait = g.id
        }
        save()
    }
    func addCoins(_ n: Int) { wallet.coins += n; save() }

    // MARK: Presente de festa (um por dia de comemoração)
    private(set) var lastGiftDay = UserDefaults.standard.string(forKey: "holiday_gift_day") ?? ""
    func canOpenGift(now: Date = .now) -> Bool { Holiday.active(at: now) != nil && lastGiftDay != Holiday.dayKey(now) }
    func openGift(now: Date = .now) {
        guard canOpenGift(now: now) else { return }
        lastGiftDay = Holiday.dayKey(now)
        UserDefaults.standard.set(lastGiftDay, forKey: "holiday_gift_day")
        addCoins(Holiday.giftCoins)
    }
    func grantCaptainRod() {
        if !wallet.owned.contains("rod_capitao") { wallet.owned.append("rod_capitao") }
        wallet.rod = "rod_capitao"
        save()
    }
    /// Gasta uma isca no lance.
    func useBait() {
        let b = loadout.bait
        guard b.pack > 0 else { return }
        wallet.baits[b.id, default: 1] -= 1
        if (wallet.baits[b.id] ?? 0) <= 0 { wallet.bait = "bait_pao" }
        save()
    }

    var discovered: Int { counts.values.filter { $0 > 0 }.count }

    // MARK: Bestiário
    func isUnlocked(_ s: FishSpecies) -> Bool {
        guard let m = s.mission else { return true }
        return progress.claimed.contains(m) || (counts[s.id] ?? 0) > 0
    }
    private func rollable(_ s: FishSpecies) -> Bool {
        guard let m = s.mission else { return true }
        return !s.grantOnly && progress.claimed.contains(m)
    }
    func canAppear(_ s: FishSpecies, in p: TimeOfDay) -> Bool { rollable(s) && s.available(in: p) }

    static func isSongMinute(_ d: Date) -> Bool {
        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
        return c.hour == 18 && (30...32).contains(c.minute ?? -1)
    }

    func roll(period: TimeOfDay, weather: WeatherKind, rareBoost: Double = 1, bait: String = "", now: Date = .now) -> FishSpecies {
        if Self.isSongMinute(now), ["bait_nota", "bait_coracao"].contains(bait), (counts["melodia"] ?? 0) == 0, let f = FishSpecies.all.first(where: { $0.id == "melodia" }) { return f }
        if weather == .rain || weather == .storm, (counts["chuvisco"] ?? 0) == 0, let f = FishSpecies.all.first(where: { $0.id == "chuvisco" }) { return f }
        let pool = FishSpecies.all.filter { canAppear($0, in: period) }
        func weight(_ s: FishSpecies) -> Double { Double(s.rarity.weight) * (s.rarity == .common ? 1 : rareBoost) }
        var r = Double.random(in: 0..<pool.reduce(0) { $0 + weight($1) })
        for s in pool {
            r -= weight(s)
            if r < 0 { return s }
        }
        return pool[0]
    }

    // MARK: Progresso
    func value(_ m: Mission) -> Int {
        switch m.metric {
        case .total: progress.total
        case .period(let p): progress.periods[p.rawValue] ?? 0
        case .rareOrBetter: progress.rare
        case .lakes: progress.lakes.count
        case .species: discovered
        case .streak: streak
        case .flag: progress.flags.contains(m.id) ? 1 : 0
        }
    }
    func isDone(_ m: Mission) -> Bool { value(m) >= m.goal }
    func isClaimed(_ m: Mission) -> Bool { progress.claimed.contains(m.id) }
    func isReady(_ m: Mission) -> Bool { isDone(m) && !isClaimed(m) && !m.auto }
    var readyCount: Int { Mission.all.filter(isReady).count }

    private static let dayFmt: DateFormatter = { let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; return f }()
    var streak: Int {
        let cal = Calendar.current
        let days = Set(progress.days)
        var d = Date.now
        if !days.contains(Self.dayFmt.string(from: d)) { d = cal.date(byAdding: .day, value: -1, to: d) ?? d }
        var n = 0
        while days.contains(Self.dayFmt.string(from: d)) {
            n += 1
            d = cal.date(byAdding: .day, value: -1, to: d) ?? d
        }
        return n
    }
    func touchDay() {
        let t = Self.dayFmt.string(from: .now)
        if !progress.days.contains(t) { progress.days.append(t); progress.days = Array(progress.days.suffix(60)); persist() }
    }

    /// Registra a pesca, atualiza missões e devolve o que foi cumprido.
    func record(_ s: FishSpecies, period: TimeOfDay, lake: Lake, loadout: Loadout, now: Date = .now) -> CatchOutcome {
        let before = Set(Mission.all.filter(isDone).map(\.id))
        let isNew = (counts[s.id] ?? 0) == 0
        counts[s.id, default: 0] += 1
        progress.total += 1
        progress.periods[period.rawValue, default: 0] += 1
        if s.rarity != .common { progress.rare += 1 }
        if !progress.lakes.contains(lake.id) { progress.lakes.append(lake.id) }
        if s.id == "melodia" { progress.flags.append("m_1830") }
        if s.id == "chuvisco" { progress.flags.append("m_rain") }
        touchDay()
        for m in Mission.all where m.auto && isDone(m) && !isClaimed(m) { progress.claimed.append(m.id) }
        let oldLevel = level
        let xp = Int(Double(s.rarity.xp) * loadout.xp)
        let holidayBonus = Holiday.active(at: now) == nil ? 1 : Holiday.coinBonus
        let coins = Int(Double(s.rarity.coinValue) * loadout.coins * holidayBonus)
        wallet.xp += xp
        wallet.coins += coins
        var cooldown: TimeInterval?
        wallet.lakeCount[lake.id, default: 0] += 1
        if (wallet.lakeCount[lake.id] ?? 0) >= Leveling.catchesPerLake {
            let t = Leveling.cooldown(level: oldLevel)
            wallet.lakeCount[lake.id] = 0
            wallet.lakeUntil = wallet.lakeUntil.filter { $0.value > now }
            wallet.lakeUntil[lake.id] = now.addingTimeInterval(t)
            cooldown = t
        }
        save()
        GameCenter.sync(self)
        let done = Mission.all.filter { isDone($0) && !before.contains($0.id) }
        return CatchOutcome(isNew: isNew, completed: done, coins: coins, xp: xp, levelUp: level > oldLevel ? level : nil, cooldown: cooldown)
    }

    @discardableResult
    func claim(_ m: Mission) -> [FishSpecies] {
        guard isReady(m) else { return [] }
        progress.claimed.append(m.id)
        save()
        GameCenter.sync(self)
        return m.species
    }

    // MARK: Conta
    func snapshot() -> CloudSave {
        CloudSave(counts: counts, progress: progress, wallet: wallet, giftDay: lastGiftDay, tutorialDone: UserDefaults.standard.bool(forKey: "tutorial_done"))
    }
    func apply(_ s: CloudSave) {
        counts = s.counts; progress = s.progress; wallet = s.wallet
        lastGiftDay = s.giftDay
        UserDefaults.standard.set(s.giftDay, forKey: "holiday_gift_day")
        UserDefaults.standard.set(s.tutorialDone, forKey: "tutorial_done")
        persist()
        UserDefaults.standard.set(false, forKey: "save_dirty")
        touchDay()
    }
    func reset() {
        apply(CloudSave(counts: [:], progress: Progress(), wallet: Wallet(), giftDay: "", tutorialDone: false))
    }
    /// Avisa que há algo novo para enviar à conta.
    func changed() {
        UserDefaults.standard.set(true, forKey: "save_dirty")
        onChange?()
    }

    private func save() {
        persist()
        changed()
    }

    private func persist() {
        if let d = try? JSONEncoder().encode(counts) { UserDefaults.standard.set(d, forKey: key) }
        if let d = try? JSONEncoder().encode(progress) { UserDefaults.standard.set(d, forKey: pkey) }
        if let d = try? JSONEncoder().encode(wallet) { UserDefaults.standard.set(d, forKey: wkey) }
    }
}

// MARK: - Tela de missões

struct MissionsView: View {
    @Environment(GameStore.self) private var store
    @State private var reveal: Mission?
    @State private var revealed: [FishSpecies] = []
    @State private var gcOff = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Missões").font(.system(size: 34, weight: .heavy))
                    Text("\(Mission.all.filter(store.isClaimed).count) de \(Mission.all.count) cumpridas · \(store.progress.total) peixes pescados")
                        .font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.muted)
                }
                Button { SFX.play(.tap); gcOff = !GameCenter.open() } label: {
                    Label("Placar e conquistas", systemImage: "gamecontroller.fill")
                }
                .buttonStyle(InkButtonStyle(color: Theme.yellow, fg: Theme.ink))
                ForEach(sorted) { m in card(m) }
            }
            .padding(20)
            .foregroundStyle(Theme.ink)
        }
        .background(Theme.cream.ignoresSafeArea())
        .alert("Game Center desconectado", isPresented: $gcOff) {
            Button("OK", role: .cancel) {}
        } message: { Text("Entre no Game Center em Ajustes do iPhone para ver o placar.") }
        .sheet(item: $reveal) { m in RevealSheet(mission: m, species: revealed) }
    }

    private var sorted: [Mission] {
        Mission.all.sorted { a, b in
            func rank(_ m: Mission) -> Int { store.isReady(m) ? 0 : store.isClaimed(m) ? 2 : 1 }
            return rank(a) < rank(b)
        }
    }

    private func card(_ m: Mission) -> some View {
        let v = min(store.value(m), m.goal), claimed = store.isClaimed(m), ready = store.isReady(m)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Image(systemName: claimed ? "checkmark.seal.fill" : m.icon)
                    .font(.system(size: 22, weight: .bold)).foregroundStyle(claimed ? .white : Theme.ink)
                    .frame(width: 46, height: 46)
                    .background(Circle().fill(claimed ? Color(hex: 0x2F9E44) : Theme.yellow))
                    .overlay(Circle().stroke(Theme.ink.opacity(0.25), lineWidth: 1))
                VStack(alignment: .leading, spacing: 2) {
                    Text(m.title).font(.system(size: 18, weight: .heavy))
                    Text(m.desc).font(.system(size: 14, weight: .medium)).foregroundStyle(Theme.muted)
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 8) {
                ProgressView(value: Double(v), total: Double(m.goal)).tint(Theme.blue)
                Text("\(v)/\(m.goal)").font(.system(size: 13, weight: .heavy)).monospacedDigit()
            }
            HStack(spacing: 6) {
                Image(systemName: "gift.fill").foregroundStyle(Theme.purple)
                Text(m.auto ? "Prêmio: \(m.part)" : "Prêmio: \(m.part) (\(m.species.count) \(m.species.count == 1 ? "peixe novo" : "peixes novos"))")
                    .font(.system(size: 13, weight: .bold))
            }
            if ready {
                Button("Resgatar prêmio") {
                    let got = store.claim(m)
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    SFX.play(.mission)
                    revealed = got; reveal = m
                }
                .buttonStyle(InkButtonStyle(color: Theme.purple))
            }
        }
        .padding(14)
        .inkCard(radius: 20)
        .opacity(claimed ? 0.75 : 1)
    }
}

extension Mission: Hashable {
    static func == (a: Mission, b: Mission) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }
}

struct RevealSheet: View {
    let mission: Mission
    let species: [FishSpecies]
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(spacing: 14) {
            Text("Missão cumprida!").font(.system(size: 30, weight: .black))
            Text(mission.part).font(.system(size: 16, weight: .bold)).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
            ScrollView {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    ForEach(species) { s in
                        VStack(spacing: 4) {
                            if let img = FishImages.image(s, silhouette: false) { Image(uiImage: img).resizable().scaledToFit().frame(height: 90) }
                            Text(s.name).font(.system(size: 14, weight: .heavy)).multilineTextAlignment(.center)
                            Text(s.rarity.title).font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.muted)
                        }
                        .padding(8).frame(maxWidth: .infinity).inkCard(radius: 16)
                    }
                }
                .padding(.bottom, 8)
            }
            Text("Esses peixes já podem aparecer nos lagos!").font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.muted)
            Button("Continuar") { SFX.play(.tap); dismiss() }.buttonStyle(InkButtonStyle())
        }
        .padding(20)
        .foregroundStyle(Theme.ink)
        .background(Theme.cream.ignoresSafeArea())
        .presentationDetents([.large])
    }
}
