// LEGACY_DISABLED: original SwiftUI/iOS18 implementation kept for reference. Not compiled in iOS 9 legacy target.
#if false
import SwiftUI

struct LakeSheet: View {
    @Environment(GameStore.self) private var store
    let lake: Lake
    let period: TimeOfDay
    let weather: WeatherKind
    let onCatch: (FishSpecies, CatchOutcome) -> Void
    @State private var fishing = false
    @State private var tug = false
    @State private var escaped = false

    private var here: [FishSpecies] { FishSpecies.all.filter { store.canAppear($0, in: period) } }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(lake.name).font(.system(size: 34, weight: .heavy))
                Text(lake.isCrack ? "Há água correndo sob o piso" : "Alcance de pesca: 3 km").font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.muted)
            }
            FishSceneView(scene: lake.isCrack ? FishScenes.mall(fishing: fishing) : FishScenes.lake(period: period, fishing: fishing)).id(fishing)
                .frame(height: 260)
                .clipShape(RoundedRectangle(cornerRadius: 24))
                .overlay(RoundedRectangle(cornerRadius: 24).stroke(Theme.ink.opacity(0.25), lineWidth: 1))
            VStack(alignment: .leading, spacing: 8) {
                Text("Peixes de \(period.title.lowercased())").font(.system(size: 17, weight: .bold))
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(here) { s in
                            let known = (store.counts[s.id] ?? 0) > 0
                            Text(known ? s.name : "???")
                                .font(.system(size: 14, weight: .bold))
                                .padding(.horizontal, 12).padding(.vertical, 8)
                                .background(Capsule().fill(known ? s.rarity.color.opacity(0.35) : Color.black.opacity(0.08)))
                                .overlay(Capsule().stroke(Theme.ink, lineWidth: 2))
                        }
                    }
                    .padding(.vertical, 3)
                }
            }
            Spacer(minLength: 0)
            let gear = store.loadout
            VStack(alignment: .leading, spacing: 2) {
                Text("\(gear.rod.name) · \(gear.line.name)")
                Text(gear.bait.pack > 0 ? "\(gear.bait.name) (\(store.wallet.baits[gear.bait.id] ?? 0))" : gear.bait.name)
                Text("Chance de fuga: \(Int((gear.escape * 100).rounded()))% · Peixes aqui: \(store.caughtHere(lake))/\(Leveling.catchesPerLake)")
                    .foregroundStyle(Theme.muted)
            }
            .font(.system(size: 13, weight: .bold))
            if escaped {
                Text("O peixe escapou! Tente de novo.").font(.system(size: 16, weight: .heavy)).foregroundStyle(Theme.red)
            }
            TimelineView(.periodic(from: .now, by: 1)) { tl in
                let wait = store.wait(lake, now: tl.date)
                Button(wait > 0 ? "\(lake.isCrack ? "Rachadura" : "Lago") descansando · \(clockText(wait))" : fishing ? "Pescando…" : "Sortear peixe") { cast() }
                    .buttonStyle(InkButtonStyle(color: wait > 0 ? Theme.muted : Theme.blue))
                    .disabled(fishing || wait > 0)
            }
        }
        .padding(20)
        .foregroundStyle(Theme.ink)
        .background(Theme.cream.ignoresSafeArea())
    }

    private func cast() {
        guard !fishing, store.wait(lake) == 0 else { return }
        fishing = true
        escaped = false
        let gear = store.loadout
        store.useBait()
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        SFX.play(.cast)
        SFX.play(.splash, after: 0.55)
        SFX.play(.reel, volume: 0.6, after: 1.1)
        withAnimation(.easeInOut(duration: 0.18).repeatForever(autoreverses: true)) { tug = true }
        Task {
            try? await Task.sleep(for: .seconds(gear.castTime))
            let now = Date.now
            let s = store.roll(period: period, weather: weather, rareBoost: gear.rare, bait: gear.bait.id, now: now)
            // peixes de missão especial nunca fogem
            if !s.grantOnly, Double.random(in: 0..<1) < gear.escape {
                fishing = false
                escaped = true
                SFX.play(.splash)
                UINotificationFeedbackGenerator().notificationOccurred(.error)
                return
            }
            let outcome = store.record(s, period: period, lake: lake, loadout: gear, now: now)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            onCatch(s, outcome)
        }
    }
}

#endif
