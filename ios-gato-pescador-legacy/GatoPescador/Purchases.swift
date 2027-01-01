// LEGACY_DISABLED: original SwiftUI/iOS18 implementation kept for reference. Not compiled in iOS 9 legacy target.
#if false
import Foundation
import RevenueCat

/// Compras com dinheiro real via RevenueCat.
@Observable
final class PurchaseService {
    static let prefix = "app.rork.n74ji6rsmtdrwga99q0ki."
    static let captainRod = prefix + "captainrod"
    static let coinPacks: [(id: String, coins: Int)] = [
        (prefix + "coins500", 500), (prefix + "coins1500", 1500), (prefix + "coins5000", 5000),
    ]

    var busy = false
    private var products: [String: StoreProduct] = [:]
    private var configured = false

    init() {
        #if DEBUG
        let key = Config.allValues["EXPO_PUBLIC_REVENUECAT_TEST_API_KEY"] ?? ""
        #else
        let key = Config.allValues["EXPO_PUBLIC_REVENUECAT_IOS_API_KEY"] ?? ""
        #endif
        if !key.isEmpty {
            Purchases.configure(withAPIKey: key)
            configured = true
        }
    }

    func price(_ id: String) -> String? { products[id]?.localizedPriceString }

    func load() async {
        guard configured, products.count < Self.coinPacks.count + 1 else { return }
        let list = await Purchases.shared.products(Self.coinPacks.map(\.id) + [Self.captainRod])
        for p in list { products[p.productIdentifier] = p }
    }

    /// Devolve uma mensagem para mostrar, ou nil se o jogador cancelou.
    func purchase(_ id: String, store: GameStore) async -> String? {
        guard configured else { return "As compras ainda não estão conectadas. Nada foi cobrado." }
        guard !busy else { return nil }
        busy = true
        defer { busy = false }
        await load()
        guard let product = products[id] else { return "Este item ainda não está disponível na App Store." }
        do {
            let result = try await Purchases.shared.purchase(product: product)
            if result.userCancelled { return nil }
            if let pack = Self.coinPacks.first(where: { $0.id == id }) {
                store.addCoins(pack.coins)
                return "\(pack.coins) moedas adicionadas!"
            }
            store.grantCaptainRod()
            return "A Vara do Capitão é sua!"
        } catch {
            switch error as? ErrorCode {
            case .purchaseCancelledError: return nil
            case .paymentPendingError: return "Pagamento pendente. Aguarde a aprovação da Apple."
            case .purchaseNotAllowedError: return "As compras estão desativadas neste aparelho."
            case .networkError, .offlineConnectionError: return "Sem conexão. Confira a internet e tente de novo."
            default: return "Não conseguimos confirmar a compra. Se houve cobrança, escreva para rafalilisolv@icloud.com."
            }
        }
    }

    func restore(store: GameStore) async -> String {
        guard configured else { return "As compras ainda não estão conectadas." }
        do {
            let info = try await Purchases.shared.restorePurchases()
            if info.allPurchasedProductIdentifiers.contains(Self.captainRod) {
                store.grantCaptainRod()
                return "Vara do Capitão restaurada."
            }
            return "Nenhuma compra para restaurar. Pacotes de moedas não podem ser restaurados."
        } catch {
            return "Não foi possível restaurar: \(error.localizedDescription)"
        }
    }
}

#endif
