import SwiftUI
import UserNotifications

@main
struct Chess_Hub_Watch_Watch_AppApp: App {
    @StateObject private var appState = AppState()
    @State private var store = PuzzleStore()
    @State private var subscriptions = SubscriptionManager()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // Route notification taps through the shared deep link pipeline.
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
    }

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(appState)
                .environment(store)
                .environment(subscriptions)
        }
        .onChange(of: scenePhase) { _, newPhase in
            // Nudge a fresh Watch Connectivity exchange so solved/favorite
            // state reconciles as soon as both devices are active, rather
            // than waiting for the next local mutation to trigger a push.
            if newPhase == .active {
                store.broadcastSharedStats()
            }
        }
    }
}
