import SwiftUI

@main
struct GatoPescadorApp: App {
    @State private var store = GameStore()
    @State private var location = LocationService()
    @State private var atmosphere = Atmosphere()
    @State private var music = MusicPlayer()
    @State private var purchases = PurchaseService()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                .environment(location)
                .environment(atmosphere)
                .environment(music)
                .environment(purchases)
                .onAppear { music.start(); SFX.preload() }
        }
    }
}
