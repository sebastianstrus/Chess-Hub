import SwiftUI

struct WatchPuzzleListView: View {
    let theme: PuzzleTheme
    @Environment(PuzzleStore.self) private var store

    var puzzles: [Puzzle] { store.puzzles(forTheme: theme) }

    var body: some View {
        Group {
            if store.isLoading {
                VStack {
                    ProgressView().tint(DS.Colors.gold)
                    Text("Loading…").font(.system(size: 11)).foregroundStyle(DS.Colors.textTertiary)
                }
            } else if puzzles.isEmpty {
                Text("No puzzles").foregroundStyle(DS.Colors.textTertiary)
            } else {
                List(Array(puzzles.prefix(100))) { puzzle in
                    NavigationLink {
                        WatchPuzzleSolverView(puzzle: puzzle, theme: theme)
                    } label: {
                        row(for: puzzle)
                    }
                }
            }
        }
        .navigationTitle(theme.localizedName)
    }

    private func row(for puzzle: Puzzle) -> some View {
        HStack(spacing: 8) {
            Image(systemName: store.isSolved(puzzle.id) ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 12))
                .foregroundStyle(store.isSolved(puzzle.id) ? DS.Colors.success : DS.Colors.textTertiary)
            VStack(alignment: .leading, spacing: 1) {
                Text("#\(puzzle.id)")
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .foregroundStyle(DS.Colors.textPrimary)
                    .lineLimit(1)
                Text("Rating \(puzzle.rating)")
                    .font(.system(size: 10))
                    .foregroundStyle(puzzle.rating.difficultyColor)
            }
            Spacer(minLength: 0)
            if store.isFavorite(puzzle.id) {
                Image(systemName: "heart.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(DS.Colors.danger)
            }
        }
    }
}
