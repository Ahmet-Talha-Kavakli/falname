import Foundation
import StoreKit

/// StoreKit 2 wrapper for credit (jeton) consumables and a premium subscription.
/// Designed to degrade gracefully: if products aren't configured (no StoreKit config
/// / App Store Connect), the app still runs and the paywall shows a friendly state.
@Observable
@MainActor
final class Store {
    // Product identifiers (mirror these in Products.storekit / App Store Connect).
    enum ProductID {
        static let credits10 = "falname.credits.10"
        static let credits50 = "falname.credits.50"
        static let credits100 = "falname.credits.100"
        static let premiumMonthly = "falname.premium.monthly"
        static let premiumYearly = "falname.premium.yearly"

        static let all: [String] = [credits10, credits50, credits100, premiumMonthly, premiumYearly]
        /// How many credits each consumable grants.
        static let creditGrants: [String: Int] = [
            credits10: 10, credits50: 50, credits100: 100
        ]
    }

    private(set) var creditProducts: [Product] = []
    private(set) var subscriptionProducts: [Product] = []
    private(set) var isPremium = false
    private(set) var loadFailed = false

    /// Callback invoked when a consumable purchase is verified — wired to CreditsManager.
    var onCreditsPurchased: ((Int) -> Void)?

    private var updatesTask: Task<Void, Never>?

    init() {
        updatesTask = listenForTransactions()
    }

    func load() async {
        do {
            let products = try await Product.products(for: ProductID.all)
            creditProducts = products
                .filter { ProductID.creditGrants.keys.contains($0.id) }
                .sorted { $0.price < $1.price }
            subscriptionProducts = products
                .filter { $0.type == .autoRenewable }
                .sorted { $0.price < $1.price }
            await refreshEntitlements()
            loadFailed = products.isEmpty
        } catch {
            loadFailed = true
        }
    }

    @discardableResult
    func purchase(_ product: Product) async -> Bool {
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                guard case .verified(let transaction) = verification else { return false }
                await grant(transaction)
                await transaction.finish()
                return true
            case .userCancelled, .pending:
                return false
            @unknown default:
                return false
            }
        } catch {
            return false
        }
    }

    func restore() async {
        try? await AppStore.sync()
        await refreshEntitlements()
    }

    private func grant(_ transaction: Transaction) async {
        if let amount = ProductID.creditGrants[transaction.productID] {
            onCreditsPurchased?(amount)
        }
        await refreshEntitlements()
    }

    private func refreshEntitlements() async {
        var premium = false
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else { continue }
            if transaction.productType == .autoRenewable, transaction.revocationDate == nil {
                premium = true
            }
        }
        isPremium = premium
    }

    private func listenForTransactions() -> Task<Void, Never> {
        Task.detached { [weak self] in
            for await update in Transaction.updates {
                guard case .verified(let transaction) = update else { continue }
                await self?.grant(transaction)
                await transaction.finish()
            }
        }
    }
}
