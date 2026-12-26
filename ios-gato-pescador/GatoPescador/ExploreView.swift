import SwiftUI
import CoreLocation
import SceneKit

struct CatchResult: Identifiable {
    let id = UUID()
    let species: FishSpecies
    let isNew: Bool
    let lake: Lake
    let period: TimeOfDay
    let weather: WeatherKind
    var missions: [Mission] = []
    var coins = 0
    var xp = 0
    var levelUp: Int? = nil
    var cooldown: TimeInterval? = nil
}

struct ExploreView: View {
    @Environment(LocationService.self) private var loc
    @Environment(Atmosphere.self) private var atmo
    @Environment(MusicPlayer.self) private var music
    @Environment(GameStore.self) private var store
    @State private var selectedID: String?
    @State private var world = WorldController()
    @State private var lakeSheet: Lake?
    @State private var result: CatchResult?
    @State private var shopSheet: LocalShop?

    private var lakes: [Lake] {
        loc.coordinate.map { world.state.indoor ? CrackGenerator.cracks(around: $0) : LakeGenerator.lakes(around: $0) } ?? []
    }
    private var nearest: Lake? {
        guard let c = loc.coordinate else { return nil }
        return lakes.min { $0.distance(from: c) < $1.distance(from: c) }
    }
    private var current: Lake? { lakes.first { $0.id == selectedID } ?? nearest }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 20)) { tl in
            let period = TimeOfDay.at(tl.date)
            ZStack {
                WorldView(controller: world).ignoresSafeArea()
                if !world.state.indoor {
                    SkyOverlay(period: period, weather: atmo.weather, holiday: Holiday.active(at: tl.date))
                }
                VStack(spacing: 0) {
                    hud(period: period, date: tl.date)
                    Spacer()
                    if world.state.indoor {
                        Label("Lugar fechado: procure rachaduras no piso", systemImage: "sparkle.magnifyingglass")
                            .font(.system(size: 14, weight: .heavy, design: .rounded)).foregroundStyle(Theme.ink)
                            .padding(.horizontal, 14).padding(.vertical, 10).inkCard(radius: 16)
                            .padding(.bottom, 8)
                    }
                    shopCard
                    bottom(period: period)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
            }
            .onChange(of: period) { _, p in world.setAppearance(p, atmo.weather) }
            .onChange(of: atmo.weather) { _, w in world.setAppearance(period, w) }
            .onAppear { world.setAppearance(period, atmo.weather) }
            .sheet(item: $lakeSheet) { lake in
                LakeSheet(lake: lake, period: period, weather: atmo.weather) { s, o in
                    let r = CatchResult(species: s, isNew: o.isNew, lake: lake, period: period, weather: atmo.weather, missions: o.completed, coins: o.coins, xp: o.xp, levelUp: o.levelUp, cooldown: o.cooldown)
                    lakeSheet = nil
                    Task {
                        try? await Task.sleep(for: .milliseconds(500))
                        result = r
                    }
                }
                .presentationDetents([.large])
            }
            .sheet(item: $shopSheet) { LocalShopView(category: $0.category) }
            .fullScreenCover(item: $result) { r in CatchView(result: r) { result = nil } }
        }
        .onAppear { world.onSelect = { SFX.play(.select); selectedID = $0 } }
        .onChange(of: loc.tick) { _, _ in syncWorld() }
        .onChange(of: selectedID) { _, _ in syncWorld() }
        .onChange(of: world.state.indoor) { _, _ in selectedID = nil; syncWorld() }
        .task { loc.start(); syncWorld() }
        .task(id: loc.tick / 5) {
            if let c = loc.coordinate { await atmo.refreshIfNeeded(c) }
        }
    }

    private func syncWorld() {
        guard let c = loc.coordinate else { return }
        world.sync(player: c, lakes: lakes, selectedID: selectedID)
    }

    private func bearing(from a: CLLocationCoordinate2D, to b: CLLocationCoordinate2D) -> Double {
        let dE = (b.longitude - a.longitude) * cos(a.latitude * .pi / 180)
        let dN = b.latitude - a.latitude
        return atan2(dE, dN) * 180 / .pi
    }

    private func hud(period: TimeOfDay, date: Date) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 8) {
                chip(icon: period.symbol, text: "\(period.title) · \(date.formatted(date: .omitted, time: .shortened))")
                chip(icon: atmo.weather == .rain ? "cloud.rain.fill" : atmo.weather == .clear ? "sun.max.fill" : "cloud.fill",
                     text: atmo.weather.title + (atmo.temperature.map { " \($0)°" } ?? ""))
                if let holiday = Holiday.active(at: date) {
                    chip(icon: holiday.symbol, text: holiday.greeting)
                    chip(icon: "plus.circle.fill", text: "Moedas +50%")
                    if let countdown = Holiday.countdown(at: date) { chip(icon: "clock.fill", text: countdown) }
                    if store.canOpenGift(now: date) {
                        Button("Abrir presente · \(Holiday.giftCoins)") { SFX.play(.mission); store.openGift() }
                            .font(.system(size: 14, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12).padding(.vertical, 10)
                            .background(Theme.blue, in: .capsule)
                    }
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 8) {
                chip(icon: "fish.fill", text: "\(store.discovered)/\(FishSpecies.all.count) peixes")
                chip(icon: "star.fill", text: "Nível \(store.level) · \(store.wallet.coins) moedas")
                if let st = world.state.status {
                    Text(st).font(.system(size: 12, weight: .bold, design: .rounded)).foregroundStyle(Theme.ink)
                        .padding(.horizontal, 10).padding(.vertical, 6).inkCard(radius: 12)
                }
                HStack(spacing: 8) {
                    roundButton("scope") { SFX.play(.tap); world.recenter() }
                    roundButton(music.muted ? "speaker.slash.fill" : "speaker.wave.2.fill") { music.muted.toggle(); SFX.play(.tap) }
                }
            }
        }
        .padding(.top, 6)
    }

    private func chip(icon: String, text: String) -> some View {
        Label(text, systemImage: icon)
            .font(.system(size: 14, weight: .bold, design: .rounded))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 12).padding(.vertical, 8)
            .inkCard(radius: 16)
    }

    private func roundButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 16, weight: .bold)).foregroundStyle(Theme.ink)
                .frame(width: 40, height: 40).inkCard(radius: 14)
        }
    }

    /// A loja escolhida no mapa; sem escolha, a que estiver ao alcance.
    @ViewBuilder
    private var shopCard: some View {
        if let c = loc.coordinate,
           let shop = world.state.shops.first(where: { "shop:\($0.id)" == selectedID })
            ?? world.state.shops.filter({ $0.distance(from: c) <= LocalShop.range }).min(by: { $0.distance(from: c) < $1.distance(from: c) }) {
            let d = shop.distance(from: c)
            let near = d <= LocalShop.range
            HStack(spacing: 10) {
                Image(systemName: shop.category.icon).font(.system(size: 18, weight: .bold)).foregroundStyle(.white)
                    .frame(width: 40, height: 40).background(Circle().fill(Color(hex: shop.category.color)))
                VStack(alignment: .leading, spacing: 1) {
                    Text(shop.category.title).font(.system(size: 16, weight: .heavy, design: .rounded))
                    Text(near ? "Você chegou!" : "\(formatDistance(d)) · chegue mais perto")
                        .font(.system(size: 13, weight: .semibold, design: .rounded)).foregroundStyle(Theme.muted)
                }
                Spacer(minLength: 0)
                Button("Entrar") { SFX.play(.tap); shopSheet = shop }
                    .font(.system(size: 15, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                    .padding(.horizontal, 16).padding(.vertical, 12)
                    .background(Theme.blue, in: .capsule)
                    .disabled(!near)
                    .opacity(near ? 1 : 0.4)
            }
            .padding(12).inkCard(radius: 18).foregroundStyle(Theme.ink)
            .padding(.bottom, 8)
        }
    }

    @ViewBuilder
    private func bottom(period: TimeOfDay) -> some View {
        if loc.status == .denied || loc.status == .restricted {
            VStack(spacing: 10) {
                Text("Ative a localização").font(.system(size: 22, weight: .heavy, design: .rounded))
                Text("O jogo precisa do GPS para mostrar os lagos perto de você.").font(.subheadline).multilineTextAlignment(.center).foregroundStyle(Theme.muted)
                Button("Abrir Ajustes") { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } }
                    .buttonStyle(InkButtonStyle())
            }
            .padding(18).inkCard().foregroundStyle(Theme.ink)
        } else if let c = loc.coordinate, let lake = current {
            let d = lake.distance(from: c)
            let range = lake.isCrack ? CrackGenerator.range : LakeGenerator.radius
            let inRange = d <= range
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(lake.name).font(.system(size: 24, weight: .heavy, design: .rounded))
                        Text(inRange ? "\(formatDistance(d)) — dentro do alcance!" : "\(formatDistance(d)) — chegue a \(formatDistance(range)) para pescar")
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundStyle(inRange ? Theme.blue : Theme.muted)
                    }
                    Spacer()
                    Image(systemName: "location.north.fill").font(.title2).foregroundStyle(inRange ? Theme.blue : Theme.muted)
                        .rotationEffect(.degrees(bearing(from: c, to: lake.coordinate) + world.state.yaw * 180 / .pi))
                }
                TimelineView(.periodic(from: .now, by: 1)) { tl in
                    let wait = store.wait(lake, now: tl.date)
                    Button(wait > 0 ? "Volte em \(clockText(wait))" : "Pescar") { SFX.play(.splash); lakeSheet = lake }
                        .buttonStyle(InkButtonStyle())
                        .disabled(!inRange || wait > 0)
                        .opacity(inRange && wait == 0 ? 1 : 0.45)
                }
            }
            .padding(18).inkCard().foregroundStyle(Theme.ink)
        } else {
            HStack(spacing: 10) {
                ProgressView()
                Text("Procurando sinal de GPS…").font(.system(size: 16, weight: .bold, design: .rounded))
            }
            .padding(16).inkCard().foregroundStyle(Theme.ink)
        }
    }
}
