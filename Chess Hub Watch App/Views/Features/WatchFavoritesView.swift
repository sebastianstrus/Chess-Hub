import SwiftUI

struct WatchFavoritesView: View {
    @Environment(PuzzleStore.self) private var store

    var favorites: [Puzzle] { store.allFavorites }

    var body: some View {
        ZStack {
            LinearGradient(colors: [DS.Colors.gradientTop, DS.Colors.gradientBottom],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            if favorites.isEmpty {
                WatchEmptyState(
                    icon: "heart",
                    tint: DS.Colors.danger,
                    title: L("No Favorites"),
                    message: L("Tap ♥ on any puzzle to save it here.")
                )
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(favorites) { puzzle in
                            NavigationLink {
                                WatchPuzzleSolverView(puzzle: puzzle, theme: .favorites)
                            } label: {
                                WatchPuzzleRow(
                                    puzzle: puzzle,
                                    isSolved: store.isSolved(puzzle.id),
                                    isFavorite: true
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 6)
                    .padding(.top, 4)
                    .padding(.bottom, 8)
                }
            }
        }
        .navigationTitle(L("Favorites"))
    }
}
