import SwiftUI

struct WatchFavoritesView: View {
    @Environment(PuzzleStore.self) private var store

    var favorites: [Puzzle] { store.allFavorites }

    var body: some View {
        Group {
            if favorites.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "heart")
                        .font(.system(size: 36))
                        .foregroundStyle(DS.Colors.danger.opacity(0.6))
                    Text("No Favorites")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(DS.Colors.textPrimary)
                    Text("Tap ♥ on any puzzle to save it here.")
                        .font(.system(size: 11))
                        .foregroundStyle(DS.Colors.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 12)
            } else {
                List(favorites) { puzzle in
                    NavigationLink {
                        WatchPuzzleSolverView(puzzle: puzzle, theme: .favorites)
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "heart.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(DS.Colors.danger)
                            VStack(alignment: .leading, spacing: 1) {
                                Text("#\(puzzle.id)")
                                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                                    .foregroundStyle(DS.Colors.textPrimary)
                                Text("Rating \(puzzle.rating)")
                                    .font(.system(size: 10))
                                    .foregroundStyle(puzzle.rating.difficultyColor)
                            }
                            Spacer(minLength: 0)
                            if store.isSolved(puzzle.id) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 12))
                                    .foregroundStyle(DS.Colors.success)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Favorites")
    }
}
