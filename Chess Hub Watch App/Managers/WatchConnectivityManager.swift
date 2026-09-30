import Foundation
#if canImport(WatchConnectivity)
import WatchConnectivity
#endif

// MARK: - Watch Connectivity Manager
//
// Bridges `solvedIDs`, `recentlySolvedIDs`, and `favoriteIDs` between the
// iPhone app and the Watch app via `WCSession`. There's no backend and no
// login, so the paired-device application context is the only channel
// available — it's delivered even while the counterpart app is
// backgrounded, and always carries the latest snapshot (superseding any
// context queued before it).
//
// Solved puzzles are merged as a set union on each side (see
// `PuzzleStore.mergeRemoteContext`), so this manager only has to move
// data — it never needs to decide whose copy is "newer".
final class WatchConnectivityManager: NSObject {
    static let shared = WatchConnectivityManager()

    static let solvedIDsKey = "solvedIDs"
    static let recentlySolvedIDsKey = "recentlySolvedIDs"
    static let favoriteIDsKey = "favoriteIDs"
    static let resetAtKey = "resetAt"

    /// Invoked whenever the paired device pushes an updated context.
    /// Delivered on a background queue by `WCSession` — callers must hop
    /// back to the main actor before touching `PuzzleStore`.
    var onReceiveContext: (([String: Any]) -> Void)?

    private override init() { super.init() }

    func activate() {
        #if canImport(WatchConnectivity)
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
        #endif
    }

    func send(solvedIDs: Set<String>, recentlySolvedIDs: [String], favoriteIDs: Set<String>, resetAt: Date?) {
        #if canImport(WatchConnectivity)
        guard WCSession.isSupported(), WCSession.default.activationState == .activated else { return }
        var context: [String: Any] = [
            Self.solvedIDsKey: Array(solvedIDs),
            Self.recentlySolvedIDsKey: recentlySolvedIDs,
            Self.favoriteIDsKey: Array(favoriteIDs)
        ]
        context[Self.resetAtKey] = resetAt
        try? WCSession.default.updateApplicationContext(context)
        #endif
    }
}

#if canImport(WatchConnectivity)
extension WatchConnectivityManager: WCSessionDelegate {
    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {}

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        onReceiveContext?(applicationContext)
    }

    #if os(iOS)
    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        // Re-activate for the next paired watch when switching between
        // multiple watches.
        session.activate()
    }
    #endif
}
#endif
