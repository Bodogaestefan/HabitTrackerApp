import Combine
import StoreKit

/// Sells HabitTracker Pro (monthly, yearly with a free trial, or lifetime) and tracks whether it's unlocked.
@MainActor
final class StoreService: ObservableObject {
    static let shared = StoreService()

    enum ProductID {
        static let yearly = "com.bodo.HabitTracker.pro.yearly"
        static let monthly = "com.bodo.HabitTracker.pro.monthly"
        static let lifetime = "com.bodo.HabitTracker.pro.lifetime"
        /// Also the order the plans are shown in.
        static let all = [yearly, monthly, lifetime]
    }

    @Published private(set) var products: [Product] = []
    @Published private(set) var isPro = false
    @Published private(set) var isLoadingProducts = false

    private var transactionUpdates: Task<Void, Never>?

    private init() {
        // Purchases can also complete outside the app (renewals, Ask to Buy, other devices).
        transactionUpdates = Task { [weak self] in
            for await update in Transaction.updates {
                if case .verified(let transaction) = update {
                    await transaction.finish()
                }
                await self?.refreshEntitlements()
            }
        }
        Task {
            await refreshEntitlements()
            await loadProducts()
        }
    }

    func loadProducts() async {
        guard !isLoadingProducts else { return }
        isLoadingProducts = true
        defer { isLoadingProducts = false }
        do {
            let loaded = try await Product.products(for: ProductID.all)
            products = loaded.sorted { ProductID.all.firstIndex(of: $0.id) ?? 0 < ProductID.all.firstIndex(of: $1.id) ?? 0 }
        } catch {
            print("Couldn't load products: \(error)")
        }
    }

    func refreshEntitlements() async {
        var unlocked = false
        for await entitlement in Transaction.currentEntitlements {
            if case .verified(let transaction) = entitlement,
               ProductID.all.contains(transaction.productID),
               transaction.revocationDate == nil {
                unlocked = true
            }
        }
        isPro = unlocked
    }

    /// Returns true if the purchase went through.
    func purchase(_ product: Product) async throws -> Bool {
        switch try await product.purchase() {
        case .success(let verification):
            guard case .verified(let transaction) = verification else { return false }
            await transaction.finish()
            await refreshEntitlements()
            return true
        case .userCancelled, .pending:
            return false
        @unknown default:
            return false
        }
    }

    func restorePurchases() async {
        try? await AppStore.sync()
        await refreshEntitlements()
    }
}
