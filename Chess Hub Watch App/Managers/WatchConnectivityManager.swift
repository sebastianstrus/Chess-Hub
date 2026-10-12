import Foundation
#if canImport(WatchConnectivity)
import WatchConnectivity
#endif

// MARK: - Watch Connectivity Manager
//
// Bridges `solvedIDs`, `recentlySolvedIDs`, `favoriteIDs`, and `isPremium`
// between the iPhone app and the Watch app via `WCSession`. There's no
// backend and no login, so the paired-device application context is the
// only channel available — it's delivered even while the counterpart app
// is backgrounded, and always carries the latest snapshot (superseding any
// context queued before it).
//
// `updateApplicationContext` replaces the whole context blob per send, so
// callers must merge into `currentContext` via `updateContext(with:)`
// rather than calling WCSession directly — otherwise a puzzle-progress
// sync and a premium-status sync would clobber each other.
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
    static let isPremiumKey = "isPremium"

    /// Invoked whenever the paired device pushes an updated context.
    /// Delivered on a background queue by `WCSession` — callers must hop
    /// back to the main actor before touching shared state. Multiple
    /// independent observers (puzzle sync, subscription sync) can each
    /// register their own handler.
    private var contextHandlers: [([String: Any]) -> Void] = []

    /// The last-known full context, so each sender only has to specify the
    /// keys it owns — `updateContext(with:)` merges them in before sending.
    private var currentContext: [String: Any] = [:]

    private override init() { super.init() }

    func activate() {
        #if canImport(WatchConnectivity)
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
        // `didReceiveApplicationContext` only fires for a *new* delivery, not
        // for context the counterpart already sent in a previous session.
        // watchOS in particular tears this app down often, so without
        // replaying the persisted context here, every cold start would
        // forget state (like premium status) until the phone happens to
        // send something again.
        replayReceivedContext()
        #endif
    }

    #if canImport(WatchConnectivity)
    private func replayReceivedContext() {
        let context = WCSession.default.receivedApplicationContext
        guard !context.isEmpty else { return }
        for handler in contextHandlers { handler(context) }
    }
    #endif

    func addContextHandler(_ handler: @escaping ([String: Any]) -> Void) {
        contextHandlers.append(handler)
    }

    func updateContext(with values: [String: Any]) {
        #if canImport(WatchConnectivity)
        guard WCSession.isSupported(), WCSession.default.activationState == .activated else { return }
        for (key, value) in values { currentContext[key] = value }
        try? WCSession.default.updateApplicationContext(currentContext)
        // `updateApplicationContext` is a "latest snapshot, eventually"
        // channel — watchOS in particular throttles its delivery in the
        // background to save power, so it can lag noticeably. When the
        // counterpart is actively reachable, also fire a message for
        // near-instant delivery; silently drop it otherwise since
        // `updateApplicationContext` already guarantees eventual delivery.
        if WCSession.default.isReachable {
            WCSession.default.sendMessage(currentContext, replyHandler: nil, errorHandler: nil)
        }
        #endif
    }

    func send(solvedIDs: Set<String>, recentlySolvedIDs: [String], favoriteIDs: Set<String>, resetAt: Date?) {
        var values: [String: Any] = [
            Self.solvedIDsKey: Array(solvedIDs),
            Self.recentlySolvedIDsKey: recentlySolvedIDs,
            Self.favoriteIDsKey: Array(favoriteIDs)
        ]
        values[Self.resetAtKey] = resetAt
        updateContext(with: values)
    }
}

#if canImport(WatchConnectivity)
extension WatchConnectivityManager: WCSessionDelegate {
    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        // Activation is asynchronous, so re-check here too in case the
        // persisted context wasn't loaded yet when `activate()` returned.
        replayReceivedContext()
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        for handler in contextHandlers {
            handler(applicationContext)
        }
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        for handler in contextHandlers {
            handler(message)
        }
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
