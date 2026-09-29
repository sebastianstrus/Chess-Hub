import SwiftUI

@main
struct Chess_Hub_Watch_Watch_AppApp: App {
    @StateObject private var appState = AppState()
    @State private var store = PuzzleStore()
    @State private var subscriptions = SubscriptionManager()

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(appState)
                .environment(store)
                .environment(subscriptions)
        }
    }
}
