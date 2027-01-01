// LEGACY_DISABLED: original SwiftUI/iOS18 implementation kept for reference. Not compiled in iOS 9 legacy target.
#if false
import GameKit
import UIKit

/// Game Center: placares e conquistas (uma por missão).
@MainActor
enum GameCenter {
    static let totalBoard = "gp.lb.total"
    static let levelBoard = "gp.lb.level"
    static let speciesBoard = "gp.lb.species"

    static func authenticate(store: GameStore) {
        GKLocalPlayer.local.authenticateHandler = { vc, _ in
            Task { @MainActor in
                if let vc {
                    let root = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow?.rootViewController }.first
                    var top = root
                    while let p = top?.presentedViewController { top = p }
                    top?.present(vc, animated: true)
                } else if GKLocalPlayer.local.isAuthenticated {
                    sync(store)
                }
            }
        }
    }

    static func sync(_ store: GameStore) {
        guard GKLocalPlayer.local.isAuthenticated else { return }
        let scores = [(totalBoard, store.progress.total), (levelBoard, store.level), (speciesBoard, store.discovered)]
        let achievements: [GKAchievement] = Mission.all.compactMap { m -> GKAchievement? in
            let a = GKAchievement(identifier: "gp.ach.\(m.id)")
            a.percentComplete = min(100, Double(store.value(m)) / Double(m.goal) * 100)
            a.showsCompletionBanner = true
            return a.percentComplete > 0 ? a : nil
        }
        Task {
            for (id, value) in scores {
                try? await GKLeaderboard.submitScore(value, context: 0, player: GKLocalPlayer.local, leaderboardIDs: [id])
            }
            try? await GKAchievement.report(achievements)
        }
    }

    /// Abre o painel. Devolve false se o jogador não está conectado.
    static func open() -> Bool {
        guard GKLocalPlayer.local.isAuthenticated else { return false }
        GKAccessPoint.shared.trigger(state: .dashboard) {}
        return true
    }
}

#endif
