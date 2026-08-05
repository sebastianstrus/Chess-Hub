//
//  Chess_HubApp.swift
//  Chess Hub
//
//  Created by Sebastian Strus on 3/14/26.
//

import SwiftUI
import UserNotifications

@main
struct Chess_HubApp: App {
    @State private var store = PuzzleStore()
    @State private var subscriptions = SubscriptionManager()
    @StateObject private var appState = AppState()

    init() {
        // Route notification taps through the shared deep link pipeline.
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(appState)
                .environment(store)
                .environment(subscriptions)
                .preferredColorScheme(.dark)
                .onOpenURL { url in
                    appState.handleDeepLink(url)
                }
        }
    }
}
     
