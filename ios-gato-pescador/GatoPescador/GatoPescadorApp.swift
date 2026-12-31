import SwiftUI

@main
struct GatoPescadorApp: App {
    @State private var store = GameStore()
    @State private var location = LocationService()
    @State private var atmosphere = Atmosphere()
    @State private var music = MusicPlayer()
    @State private var purchases = PurchaseService()
    @State private var auth = AuthManager()
    @State private var sync = CloudSync()

    var body: some Scene {
        WindowGroup {
            AccountGate()
                .environment(auth)
                .environment(sync)
                .environment(store)
                .environment(location)
                .environment(atmosphere)
                .environment(music)
                .environment(purchases)
                .onAppear { music.start(); SFX.preload() }
        }
    }
}
