import Foundation
import StoreKit
import SwiftUI

// MARK: - Product IDs

enum PremiumProductID: String, CaseIterable {
    case monthly  = "com.chesshub.premium.monthly"
    case yearly   = "com.chesshub.premium.yearly"
    case lifetime = "com.chesshub.premium.lifetime"

    static var all: [String] { allCases.map(\.rawValue) }
    static var subscriptions: [String] { [monthly.rawValue, yearly.rawValue] }
}

// MARK: - Subscription Manager

@Observable
@MainActor
final class SubscriptionManager {

    // MARK: State

    private(set) var products: [Product] = []
    private(set) var isPremium: Bool = false
    private(set) var isTrialEligible: Bool = true
    private(set) var purchaseInProgress: Bool = false
    private(set) var loadError: String?
    /// Set when a purchase attempt throws, so the UI can tell the user instead of failing silently.
    var purchaseError: String?

    @ObservationIgnored
    private nonisolated(unsafe) var updatesTask: Task<Void, Never>?

    /// Pushes `isPremium` to the paired Watch app so it doesn't have to rely
    /// solely on its own (slower, less reliable) entitlement lookup.
    private let connectivity = WatchConnectivityManager.shared

    // MARK: Lifecycle

    init() {
        connectivity.activate()
        updatesTask = listenForTransactionUpdates()
        Task {
            await loadProducts()
            await refreshEntitlements()
            await refreshTrialEligibility()
        }
    }

    deinit {
        updatesTask?.cancel()
    }

    // MARK: Loading

    func loadProducts() async {
        do {
            let fetched = try await Product.products(for: PremiumProductID.all)
            products = fetched.sorted { lhs, rhs in
                order(for: lhs.id) < order(for: rhs.id)
            }
            loadError = fetched.isEmpty ? "No products available." : nil
        } catch {
            loadError = error.localizedDescription
        }
    }

    private func order(for id: String) -> Int {
        switch id {
        case PremiumProductID.monthly.rawValue:  return 0
        case PremiumProductID.yearly.rawValue:   return 1
        case PremiumProductID.lifetime.rawValue: return 2
        default: return 99
        }
    }

    // MARK: Purchase / Restore

    /// `purchaseAction` comes from SwiftUI's `@Environment(\.purchase)`, which supplies the window
    /// scene needed to present the payment sheet. Calling `product.purchase()` with no scene can
    /// fail to show the sheet, which looks like a button that does nothing.
    func purchase(_ product: Product, using purchaseAction: PurchaseAction) async -> Bool {
        purchaseInProgress = true
        defer { purchaseInProgress = false }

        do {
            let result = try await purchaseAction(product)
            switch result {
            case .success(let verification):
                let transaction = try checkVerified(verification)
                // Grant access immediately from the verified transaction we already hold.
                // Transaction.currentEntitlements can lag in the StoreKit test environment,
                // especially for subscriptions that start with a free trial.
                if PremiumProductID.all.contains(transaction.productID),
                   transaction.revocationDate == nil,
                   transaction.expirationDate.map({ $0 > Date() }) ?? true {
                    isPremium = true
                    broadcastPremiumStatus()
                }
                await transaction.finish()
                await refreshEntitlements()
                await refreshTrialEligibility()
                return true
            case .userCancelled, .pending:
                return false
            @unknown default:
                return false
            }
        } catch {
            loadError = error.localizedDescription
            purchaseError = error.localizedDescription
            return false
        }
    }

    func restore() async {
        do {
            try await AppStore.sync()
        } catch {
            loadError = error.localizedDescription
        }
        await refreshEntitlements()
        await refreshTrialEligibility()
    }

    // MARK: Entitlements

    func refreshEntitlements() async {
        var active = false
        var sawAny = false
        for await result in Transaction.currentEntitlements {
            sawAny = true
            if let transaction = try? checkVerified(result),
               PremiumProductID.all.contains(transaction.productID),
               transaction.revocationDate == nil {
                if let expiration = transaction.expirationDate, expiration < Date() {
                    continue
                }
                active = true
                break
            }
        }
        // Only downgrade to non-premium if we actually observed entitlements to evaluate.
        // Transaction.currentEntitlements can briefly return an empty sequence right after
        // a purchase in the StoreKit test environment; don't clobber a freshly-granted state.
        if active {
            isPremium = true
            broadcastPremiumStatus()
        } else if sawAny {
            isPremium = false
            broadcastPremiumStatus()
        }
    }

    // MARK: Trial Eligibility

    func refreshTrialEligibility() async {
        // Trial eligibility applies to the auto-renewable subscription group.
        // If any transaction in the group has been used, the user is no longer eligible.
        var everSubscribed = false
        for await result in Transaction.all {
            if case .verified(let transaction) = result,
               PremiumProductID.subscriptions.contains(transaction.productID) {
                everSubscribed = true
                break
            }
        }
        isTrialEligible = !everSubscribed
    }

    // MARK: - Helpers

    private func listenForTransactionUpdates() -> Task<Void, Never> {
        Task.detached { [weak self] in
            for await update in Transaction.updates {
                guard let self else { return }
                if case .verified(let transaction) = update {
                    await self.applyVerifiedTransaction(transaction)
                    await transaction.finish()
                    await self.refreshEntitlements()
                    await self.refreshTrialEligibility()
                }
            }
        }
    }

    private func applyVerifiedTransaction(_ transaction: StoreKit.Transaction) {
        guard PremiumProductID.all.contains(transaction.productID),
              transaction.revocationDate == nil,
              transaction.expirationDate.map({ $0 > Date() }) ?? true else { return }
        isPremium = true
        broadcastPremiumStatus()
    }

    private func broadcastPremiumStatus() {
        connectivity.updateContext(with: [WatchConnectivityManager.isPremiumKey: isPremium])
    }

    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified(_, let error):
            throw error
        case .verified(let value):
            return value
        }
    }

    // MARK: - Product Convenience

    var monthlyProduct: Product? {
        products.first { $0.id == PremiumProductID.monthly.rawValue }
    }
    var yearlyProduct: Product? {
        products.first { $0.id == PremiumProductID.yearly.rawValue }
    }
    var lifetimeProduct: Product? {
        products.first { $0.id == PremiumProductID.lifetime.rawValue }
    }

    /// True if this product is an auto-renewable subscription that offers a free trial
    /// AND the user is currently eligible for it.
    func showTrialLabel(for product: Product) -> Bool {
        guard isTrialEligible else { return false }
        guard PremiumProductID.subscriptions.contains(product.id) else { return false }
        return product.subscription?.introductoryOffer?.paymentMode == .freeTrial
    }
}
