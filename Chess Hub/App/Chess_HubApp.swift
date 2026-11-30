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
    @State private var languageManager = LanguageManager.shared
    @StateObject private var appState = AppState()
    @Environment(\.scenePhase) private var scenePhase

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
                .environment(languageManager)
                .environment(\.locale, languageManager.interfaceLocale)
                .environment(\.layoutDirection, languageManager.layoutDirection)
                .id(languageManager.language)
                .onAppear { languageManager.applyUIKitLayoutDirection() }
                .preferredColorScheme(.dark)
                .onOpenURL { url in
                    appState.handleDeepLink(url)
                }
        }
        .onChange(of: scenePhase) { _, newPhase in
            // Re-evaluate the daily puzzle when returning to foreground so a
            // new day picks a fresh puzzle without requiring a relaunch.
            if newPhase == .active {
                store.refreshDailyPuzzleIfNeeded()
                // Nudge a fresh Watch Connectivity exchange so solved/favorite
                // state reconciles as soon as both devices are active, rather
                // than waiting for the next local mutation to trigger a push.
                store.broadcastSharedStats()
            }
        }
    }
}
     
