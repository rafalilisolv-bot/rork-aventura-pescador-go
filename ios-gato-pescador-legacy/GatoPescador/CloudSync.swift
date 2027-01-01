// LEGACY_DISABLED: original SwiftUI/iOS18 implementation kept for reference. Not compiled in iOS 9 legacy target.
#if false
import Foundation
import RevenueCat

struct CloudSave: Codable {
    var counts: [String: Int]
    var progress: Progress
    var wallet: Wallet
    var giftDay: String
    var tutorialDone: Bool
}

private struct SaveRow: Codable { let data: CloudSave }
private struct SaveUpload: Encodable { let user_id: String; let data: CloudSave; let updated_at: String }
private struct ProfileRow: Decodable { let nickname: String }

/// Mantém o progresso do aparelho igual ao da conta.
@Observable
final class CloudSync {
    enum State { case loading, needsProfile, ready, failed(String) }
    var state: State = .loading
    var nickname = UserDefaults.standard.string(forKey: "nickname") ?? ""

    @ObservationIgnored private var auth: AuthManager?
    @ObservationIgnored private var store: GameStore?
    @ObservationIgnored private var userID = ""
    @ObservationIgnored private var pending: Task<Void, Never>?

    private var defaults: UserDefaults { .standard }

    func start(auth: AuthManager, store: GameStore, userID: String) async {
        self.auth = auth; self.store = store; self.userID = userID
        state = .loading
        store.onChange = { [weak self] in self?.schedule() }
        let owner = defaults.string(forKey: "save_owner") ?? ""
        do {
            let data = try await Backend.send("/rest/v1/saves?select=data&user_id=eq.\(userID)", auth: auth)
            let remote = try JSONDecoder().decode([SaveRow].self, from: data).first?.data
            let dirty = defaults.bool(forKey: "save_dirty")
            if let remote, !(owner == userID && dirty) {
                store.apply(remote)
                defaults.set(userID, forKey: "save_owner")
            } else {
                // Conta nova: aproveita o que já foi jogado neste aparelho, se não for de outra conta.
                if !owner.isEmpty, owner != userID { store.reset() }
                defaults.set(userID, forKey: "save_owner")
                try await push()
            }
            let profile = try JSONDecoder().decode([ProfileRow].self, from: await Backend.send("/rest/v1/profiles?select=nickname&user_id=eq.\(userID)", auth: auth))
            if let p = profile.first {
                setNickname(p.nickname)
                state = .ready
            } else {
                state = .needsProfile
            }
            if Purchases.isConfigured { _ = try? await Purchases.shared.logIn(userID) }
        } catch {
            // Sem internet: quem já entrou neste aparelho continua jogando e sincroniza depois.
            if owner == userID, !nickname.isEmpty { state = .ready }
            else { state = .failed(error.localizedDescription) }
        }
    }

    func setNickname(_ name: String) {
        nickname = name
        defaults.set(name, forKey: "nickname")
    }

    private func schedule() {
        pending?.cancel()
        pending = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            try? await self?.push()
        }
    }

    /// Envia o progresso agora (também ao sair do app).
    func push() async throws {
        guard let auth, let store, !userID.isEmpty, defaults.string(forKey: "save_owner") == userID else { return }
        let snapshot = store.snapshot()
        let body = try JSONEncoder().encode(SaveUpload(user_id: userID, data: snapshot, updated_at: Date.now.ISO8601Format()))
        defaults.set(false, forKey: "save_dirty")
        do {
            try await Backend.send("/rest/v1/saves?on_conflict=user_id", method: "POST", body: body, prefer: "resolution=merge-duplicates", auth: auth)
        } catch {
            defaults.set(true, forKey: "save_dirty")
            throw error
        }
    }

    /// Apaga o que ficou neste aparelho depois de sair ou excluir a conta.
    func forget(keepProgress: Bool = false) async {
        pending?.cancel()
        userID = ""
        store?.onChange = nil
        if !keepProgress { store?.reset() }
        for key in ["save_owner", "save_dirty", "nickname"] { defaults.removeObject(forKey: key) }
        nickname = ""
        state = .loading
        if Purchases.isConfigured { _ = try? await Purchases.shared.logOut() }
    }
}

#endif
