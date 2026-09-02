import SwiftUI

struct MainTabView: View {
    @Environment(PuzzleStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView {
            HomeView()
                .tabItem { Label(String(localized: "tab.home"), systemImage: "house.fill") }

            PuzzleLibraryView()
                .tabItem { Label(String(localized: "tab.puzzles"), systemImage: "square.grid.2x2.fill") }

            FavoritesView()
                .tabItem { Label(String(localized: "tab.favorites"), systemImage: "heart.fill") }
            
            SettingsView()
                .tabItem { Label(String(localized: "tab.settings"), systemImage: "gearshape.fill") }
        }
        .tint(DS.Colors.gold)
        .preferredColorScheme(.dark)
        .onAppear {
            configureTabBar()
            // Always clear badge when app opens
            NotificationManager.shared.resetBadgeCount()
        }
        .onChange(of: scenePhase) { oldPhase, newPhase in
            // Clear badge whenever app becomes active (comes from background)
            if newPhase == .active {
                NotificationManager.shared.resetBadgeCount()
                // Pick up any widget-side completions (e.g. daily puzzle
                // solved from the interactive widget while the app was
                // backgrounded) so the UI reflects them immediately.
                store.syncFromSharedStorage()
            }
        }
    }

    private func configureTabBar() {
        let appearance = UITabBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = UIColor(DS.Colors.surface)
        let normal   = UIColor(DS.Colors.textTertiary)
        let selected = UIColor(DS.Colors.gold)
        appearance.stackedLayoutAppearance.normal.iconColor   = normal
        appearance.stackedLayoutAppearance.normal.titleTextAttributes   = [.foregroundColor: normal]
        appearance.stackedLayoutAppearance.selected.iconColor = selected
        appearance.stackedLayoutAppearance.selected.titleTextAttributes = [.foregroundColor: selected]
        UITabBar.appearance().standardAppearance    = appearance
        UITabBar.appearance().scrollEdgeAppearance  = appearance
    }
}
