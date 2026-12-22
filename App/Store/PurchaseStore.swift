import StoreKit
import SwiftUI

/// One-time unlocks and consumables through StoreKit 2. No subscriptions.
/// Prices, including the lower ones in some countries, come from App Store Connect.
@MainActor
final class PurchaseStore: ObservableObject {
    @Published private(set) var products: [String: Product] = [:]
    @Published private(set) var entitlements = Entitlements()
    @Published private(set) var isBusy = false
    /// A localisation key to show in an alert, or nil.
    @Published var messageKey: String?

    /// Adds a consumable to the wallet. Called before the transaction is finished.
    var onConsumable: ((_ productID: String, _ transactionID: String) -> Void)?

    private var updates: Task<Void, Never>?

    /// Set `onConsumable` first: unfinished purchases are delivered immediately.
    func start() {
        guard updates == nil else { return }
        updates = Task { [weak self] in
            for await result in StoreKit.Transaction.updates { await self?.handle(result) }
        }
        Task {
            // What is already owned first: it needs no network, and prices can wait.
            await refreshEntitlements()
            for await result in StoreKit.Transaction.unfinished { await handle(result) }
            await loadProducts()
        }
    }

    func loadProducts() async {
        guard let list = try? await Product.products(for: ProductID.all) else { return }
        products = Dictionary(uniqueKeysWithValues: list.map { ($0.id, $0) })
    }

    /// The localised price from the App Store, or nil while it is unavailable.
    func price(_ productID: String) -> String? { products[productID]?.displayPrice }

    func buy(_ productID: String) async {
        if products[productID] == nil { await loadProducts() }
        guard let product = products[productID] else {
            messageKey = "store.unavailable"
            return
        }
        isBusy = true
        defer { isBusy = false }
        do {
            switch try await product.purchase() {
            case .success(let result): await handle(result)
            case .pending: messageKey = "store.pending"
            case .userCancelled: break
            @unknown default: break
            }
        } catch {
            messageKey = "store.failed"
        }
    }

    func restore() async {
        isBusy = true
        defer { isBusy = false }
        do {
            try await AppStore.sync()
            await refreshEntitlements()
            messageKey = entitlements.owned.isEmpty ? "store.nothingToRestore" : "store.restored"
        } catch {
            messageKey = "store.failed"
        }
    }

    private func handle(_ result: VerificationResult<StoreKit.Transaction>) async {
        guard case .verified(let transaction) = result else { return }
        if ProductID.consumables.contains(transaction.productID), transaction.revocationDate == nil {
            onConsumable?(transaction.productID, String(transaction.id))
        }
        await transaction.finish()
        await refreshEntitlements()
    }

    private func refreshEntitlements() async {
        var owned = Set<String>()
        for await result in StoreKit.Transaction.currentEntitlements {
            guard case .verified(let transaction) = result, transaction.revocationDate == nil,
                  !ProductID.consumables.contains(transaction.productID) else { continue }
            owned.insert(transaction.productID)
        }
        entitlements = Entitlements(owned: owned)
    }
}
