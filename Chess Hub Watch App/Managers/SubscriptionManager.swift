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
// Read-only: the Watch app never sells or manages the subscription. It
// reflects the entitlement granted to the paired Apple ID's App Store
// account, combined with a direct push from the iPhone app over
// WatchConnectivity — the iPhone's own purchase/refresh flow is the
// faster, more reliable source, while the local StoreKit lookup lets this
// view work even if the iPhone has never sent anything (e.g. right after
// a fresh pairing).

@Observable
@MainActor
final class SubscriptionManager {

    private(set) var isPremium: Bool = false

    /// True once the local StoreKit lookup has found a verified, active
    /// entitlement on this device.
    @ObservationIgnored
    private var locallyVerified = false

    /// Last value pushed by the iPhone app over WatchConnectivity.
    @ObservationIgnored
    private var syncedFromPhone = false

    @ObservationIgnored
    private nonisolated(unsafe) var updatesTask: Task<Void, Never>?

    private let connectivity = WatchConnectivityManager.shared

    init() {
        connectivity.addContextHandler { [weak self] context in
            guard let synced = context[WatchConnectivityManager.isPremiumKey] as? Bool else { return }
            Task { @MainActor in
                self?.applySyncedPremium(synced)
            }
        }
        connectivity.activate()
        updatesTask = listenForTransactionUpdates()
        Task { await refreshEntitlements() }
    }

    deinit {
        updatesTask?.cancel()
    }

    private func applySyncedPremium(_ value: Bool) {
        syncedFromPhone = value
        isPremium = locallyVerified || syncedFromPhone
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
            locallyVerified = true
        } else if sawAny {
            locallyVerified = false
        }
        isPremium = locallyVerified || syncedFromPhone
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
