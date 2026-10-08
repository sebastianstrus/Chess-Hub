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
            ZStack {
                RoundedRectangle(cornerRadius: 6)
                    .fill(DS.Colors.surface)
                    .frame(width: 36, height: 36)
                    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(store.isSolved(puzzle.id) ? DS.Colors.success.opacity(0.4) : DS.Colors.border, lineWidth: 1))
                StaticChessBoard(fen: puzzle.fen, flipped: !puzzle.playerIsWhite)
                    .frame(width: 30, height: 30)
                    .clipShape(RoundedRectangle(cornerRadius: 3))
            }
            .frame(width: 36, height: 36)
            .overlay(alignment: .bottomTrailing) {
                if store.isSolved(puzzle.id) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(DS.Colors.success)
                        .background(Circle().fill(DS.Colors.surface))
                        .offset(x: 3, y: 3)
                }
            }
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
