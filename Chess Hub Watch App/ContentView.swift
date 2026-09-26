import SwiftUI

struct RootTabView: View {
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
    }
}
