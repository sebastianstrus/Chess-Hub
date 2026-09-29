import Foundation
import StoreKit

// MARK: - Product IDs
// Must match the iOS app's product identifiers exactly — entitlements are
// looked up by product ID against the shared Apple ID's purchase history.

enum PremiumProductID: String, CaseIterable {
    case monthly  = "com.chesshub.premium.monthly"
    case yearly   = "com.chesshub.premium.yearly"
    case lifetime = "com.chesshub.premium.lifetime"

    static var all: [String] { allCases.map(\.rawValue) }
}

// MARK: - Subscription Manager (Watch)
// Read-only: the Watch app never sells or manages the subscription. It only
// reflects the entitlement already granted to the paired Apple ID's App
// Store account — the same one used to purchase Premium in the iPhone app.

@Observable
@MainActor
final class SubscriptionManager {

    private(set) var isPremium: Bool = false

    @ObservationIgnored
    private nonisolated(unsafe) var updatesTask: Task<Void, Never>?

    init() {
        updatesTask = listenForTransactionUpdates()
        Task { await refreshEntitlements() }
    }

    deinit {
        updatesTask?.cancel()
    }

    func refreshEntitlements() async {
        var active = false
        var sawAny = false
        for await result in Transaction.currentEntitlements {
            sawAny = true
            if case .verified(let transaction) = result,
               PremiumProductID.all.contains(transaction.productID),
               transaction.revocationDate == nil {
                if let expiration = transaction.expirationDate, expiration < Date() {
                    continue
                }
                active = true
                break
            }
        }
        // Only downgrade if we actually observed entitlements to evaluate.
        if active {
            isPremium = true
        } else if sawAny {
            isPremium = false
        }
    }

    private func listenForTransactionUpdates() -> Task<Void, Never> {
        Task.detached { [weak self] in
            for await update in Transaction.updates {
                guard let self else { return }
                if case .verified = update {
                    await self.refreshEntitlements()
                }
            }
        }
    }
}
