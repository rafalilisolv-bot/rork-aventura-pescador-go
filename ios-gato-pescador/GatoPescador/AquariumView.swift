import SwiftUI

struct AquariumView: View {
    @Environment(GameStore.self) private var store
    @State private var filter: TimeOfDay?
    @State private var sceneID = 0
    @State private var detail: FishSpecies?

    private var inTank: [FishSpecies] {
        FishSpecies.all.flatMap { s in Array(repeating: s, count: min(store.counts[s.id] ?? 0, 3)) }
    }
    private var shown: [FishSpecies] { FishSpecies.all.filter { filter == nil || $0.available(in: filter!) } }
    private var signature: String { inTank.map(\.id).joined(separator: ",") }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Meu Aquário").font(.system(size: 34, weight: .heavy, design: .rounded))
                    Text("\(store.discovered) de \(FishSpecies.all.count) espécies")
                        .font(.system(size: 16, weight: .semibold, design: .rounded)).foregroundStyle(Theme.muted)
                }
                ZStack {
                    FishSceneView(scene: FishScenes.aquarium(inTank)).id(signature)
                    if inTank.isEmpty {
                        Text("Seu aquário está vazio.\nVá pescar em um lago!")
                            .font(.system(size: 18, weight: .heavy, design: .rounded)).multilineTextAlignment(.center)
                            .foregroundStyle(.white).shadow(color: .black.opacity(0.4), radius: 3)
                    }
                }
                .frame(height: 300)
                .clipShape(RoundedRectangle(cornerRadius: 26))
                .overlay(RoundedRectangle(cornerRadius: 26).stroke(Theme.ink, lineWidth: 3))
                .background(RoundedRectangle(cornerRadius: 26).fill(Theme.ink).offset(x: 3, y: 5))

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        chip("Todos", active: filter == nil) { filter = nil }
                        ForEach(TimeOfDay.allCases) { p in chip(p.title, active: filter == p) { filter = p } }
                    }
                    .padding(.vertical, 4)
                }

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 16) {
                    ForEach(shown) { s in card(s) }
                }
            }
            .padding(20)
            .foregroundStyle(Theme.ink)
        }
        .background(Theme.cream.ignoresSafeArea())
        .sheet(item: $detail) { s in FishDetailSheet(species: s).presentationDetents([.large]) }
    }

    private func chip(_ t: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(t).font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(active ? .white : Theme.ink)
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background(Capsule().fill(active ? Theme.blue : Theme.cream))
                .overlay(Capsule().stroke(Theme.ink, lineWidth: 2.5))
        }
    }

    private func card(_ s: FishSpecies) -> some View {
        let n = store.counts[s.id] ?? 0
        return VStack(spacing: 6) {
            Group {
                if let img = FishImages.image(s, silhouette: n == 0) {
                    Image(uiImage: img).resizable().scaledToFit()
                } else {
                    Image(systemName: "fish.fill").font(.largeTitle)
                }
            }
            .frame(height: 120)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            Text(n > 0 ? s.name : "???").font(.system(size: 15, weight: .heavy, design: .rounded)).lineLimit(1).minimumScaleFactor(0.7)
            HStack(spacing: 6) {
                Circle().fill(s.rarity.color).frame(width: 10, height: 10).overlay(Circle().stroke(Theme.ink, lineWidth: 1.5))
                Text(n > 0 ? "\(s.rarity.title) · ×\(n)" : (store.isUnlocked(s) ? "Não descoberto" : "🔒 Missão"))
                    .font(.system(size: 12, weight: .semibold, design: .rounded)).foregroundStyle(Theme.muted)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity)
        .inkCard(radius: 20)
        .onTapGesture { if n > 0 { SFX.play(.select); detail = s } }
    }
}

struct FishDetailSheet: View {
    @Environment(GameStore.self) private var store
    let species: FishSpecies
    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 8) {
                Text(species.rarity.title).font(.system(size: 15, weight: .black, design: .rounded))
                    .foregroundStyle(species.rarity == .common ? Theme.ink : .white)
                    .padding(.horizontal, 14).padding(.vertical, 6)
                    .background(Capsule().fill(species.rarity.color)).overlay(Capsule().stroke(Theme.ink, lineWidth: 3))
                Text("×\(store.counts[species.id] ?? 0)").font(.system(size: 15, weight: .heavy, design: .rounded))
            }
            FishSceneView(scene: FishScenes.display(species)).frame(height: 260)
            Text(species.name).font(.system(size: 34, weight: .black, design: .rounded))
            Text(species.desc).font(.system(size: 17, weight: .medium, design: .rounded)).multilineTextAlignment(.center).foregroundStyle(Theme.muted)
            Text(species.periods.isEmpty ? "Aparece a qualquer hora" : "Aparece: " + species.periods.map(\.title).joined(separator: ", "))
                .font(.system(size: 14, weight: .bold, design: .rounded))
            Spacer(minLength: 0)
        }
        .padding(20)
        .foregroundStyle(Theme.ink)
        .background(Theme.cream.ignoresSafeArea())
    }
}
