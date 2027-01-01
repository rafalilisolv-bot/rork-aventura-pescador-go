// LEGACY_DISABLED: original SwiftUI/iOS18 implementation kept for reference. Not compiled in iOS 9 legacy target.
#if false
import SwiftUI
import CoreLocation

struct ContentView: View {
    @Environment(GameStore.self) private var store
    @AppStorage("tutorial_done") private var tutorialDone = false

    @State private var tab = RorkScreenshotMode.scenario == "app-store" ? RorkScreenshotMode.target ?? "explore" : "explore"

    private var demo: Bool { RorkScreenshotMode.scenario == "app-store" }

    var body: some View {
        ZStack {
            TabView(selection: $tab) {
                ExploreView()
                    .screenshotScreen("explore", scenario: "app-store")
                    .tag("explore")
                    .tabItem { Label("Explorar", systemImage: "map.fill") }
                MissionsView()
                    .screenshotScreen("missions", scenario: "app-store")
                    .tag("missions")
                    .tabItem { Label("Missões", systemImage: "flag.checkered") }
                    .badge(store.readyCount)
                ShopView()
                    .screenshotScreen("shop", scenario: "app-store")
                    .tag("shop")
                    .tabItem { Label("Loja", systemImage: "bag.fill") }
                AquariumView()
                    .screenshotScreen("aquarium", scenario: "app-store")
                    .tag("aquarium")
                    .tabItem { Label("Coleção", systemImage: "fish.fill") }
                CommunityView()
                    .screenshotScreen("community", scenario: "app-store")
                    .tag("community")
                    .tabItem { Label("Comunidade", systemImage: "bubble.left.and.bubble.right.fill") }
            }
            .tint(Theme.blue)
            if demo, tab == "catch", let lake = LakeGenerator.lakes(around: CLLocationCoordinate2D(latitude: -12.9831, longitude: -38.5053)).first,
               let species = FishSpecies.all.first(where: { $0.id == "dourado" }) {
                CatchView(result: CatchResult(species: species, isNew: true, lake: lake, period: .at(.now), weather: .clear, coins: species.rarity.coinValue, xp: species.rarity.xp)) { tab = "explore" }
                    .screenshotScreen("catch", scenario: "app-store")
            }
            if !tutorialDone, !demo {
                TutorialView {
                    tutorialDone = true
                    store.changed()
                    GameCenter.authenticate(store: store)
                }
            }
        }
        .task { if tutorialDone, !demo { GameCenter.authenticate(store: store) } }
    }
}

#endif
