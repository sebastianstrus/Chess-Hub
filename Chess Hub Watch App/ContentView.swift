import SwiftUI

struct RootTabView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(PuzzleStore.self) private var store

    var body: some View {
        TabView {
            NavigationStack { WatchHomeView() }
                .tag(0)

            NavigationStack { WatchPuzzleLibraryView() }
                .tag(1)

            NavigationStack { WatchFavoritesView() }
                .tag(2)

            NavigationStack { WatchSettingsView() }
                .tag(3)
        }
        .tabViewStyle(.verticalPage)
        .sheet(isPresented: $appState.showDailyPuzzle) {
            DailyPuzzleDeepLinkDestination()
                .environment(\.layoutDirection, LanguageManager.shared.layoutDirection)
        }
    }
}

/// Presented modally when the user taps the daily puzzle reminder
/// notification. Waits for `PuzzleStore` to finish loading and then shows
/// the daily puzzle, same as tapping the daily puzzle card on the home tab.
private struct DailyPuzzleDeepLinkDestination: View {
    @Environment(PuzzleStore.self) private var store

    var body: some View {
        if let puzzle = store.dailyPuzzle {
            WatchPuzzleSolverView(puzzle: puzzle)
        } else {
            ZStack {
                DS.Colors.background.ignoresSafeArea()
                ProgressView().tint(DS.Colors.gold)
            }
        }
    }
}
