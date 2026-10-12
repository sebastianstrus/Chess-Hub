import SwiftUI

struct WatchPuzzleListView: View {
    let theme: PuzzleTheme
    @Environment(PuzzleStore.self) private var store

    var puzzles: [Puzzle] { store.puzzles(forTheme: theme) }

    var body: some View {
        ZStack {
            LinearGradient(colors: [DS.Colors.gradientTop, DS.Colors.gradientBottom],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            if store.isLoading {
                VStack(spacing: 6) {
                    ProgressView().tint(DS.Colors.gold)
                    Text(L("Loading…")).font(.system(size: 11)).foregroundStyle(DS.Colors.textTertiary)
                }
            } else if puzzles.isEmpty {
                WatchEmptyState(icon: "square.stack.3d.up.slash", tint: DS.Colors.textTertiary, title: L("No puzzles"))
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(Array(puzzles.prefix(100))) { puzzle in
                            NavigationLink {
                                WatchPuzzleSolverView(puzzle: puzzle, theme: theme)
                            } label: {
                                WatchPuzzleRow(
                                    puzzle: puzzle,
                                    isSolved: store.isSolved(puzzle.id),
                                    isFavorite: store.isFavorite(puzzle.id)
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
        .navigationTitle(theme.localizedName)
    }
}

// MARK: - Shared Puzzle Row Card
// Used by WatchPuzzleListView and WatchFavoritesView so every puzzle list in
// the watch app shares the same premium card treatment.

struct WatchPuzzleRow: View {
    let puzzle: Puzzle
    let isSolved: Bool
    let isFavorite: Bool

    var body: some View {
        HStack(spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 6)
                    .fill(DS.Colors.surface)
                    .frame(width: 36, height: 36)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(
                                isSolved
                                    ? AnyShapeStyle(LinearGradient(colors: [DS.Colors.success.opacity(0.6), DS.Colors.success.opacity(0.15)],
                                                                   startPoint: .topLeading, endPoint: .bottomTrailing))
                                    : AnyShapeStyle(DS.Colors.border),
                                lineWidth: 1
                            )
                    )
                StaticChessBoard(fen: puzzle.fen, flipped: !puzzle.playerIsWhite)
                    .frame(width: 30, height: 30)
                    .clipShape(RoundedRectangle(cornerRadius: 3))
            }
            .frame(width: 36, height: 36)
            .overlay(alignment: .bottomTrailing) {
                if isSolved {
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
                Text(L("Rating \(puzzle.rating)"))
                    .font(.system(size: 10))
                    .foregroundStyle(puzzle.rating.difficultyColor)
            }
            Spacer(minLength: 0)
            if isFavorite {
                Image(systemName: "heart.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(DS.Colors.danger)
            }
        }
        .padding(8)
        .background(DS.Colors.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
        .overlay(
            RoundedRectangle(cornerRadius: DS.Radius.md)
                .strokeBorder(isSolved ? DS.Colors.success.opacity(0.2) : DS.Colors.border, lineWidth: 1)
        )
    }
}

// MARK: - Shared Empty State

struct WatchEmptyState: View {
    let icon: String
    var tint: Color = DS.Colors.textTertiary
    let title: String
    var message: String? = nil

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle().fill(tint.opacity(0.12)).frame(width: 56, height: 56)
                    .overlay(Circle().strokeBorder(tint.opacity(0.25), lineWidth: 1))
                Image(systemName: icon)
                    .font(.system(size: 22))
                    .foregroundStyle(tint)
            }
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(DS.Colors.textPrimary)
                .multilineTextAlignment(.center)
            if let message {
                Text(message)
                    .font(.system(size: 10))
                    .foregroundStyle(DS.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
            }
        }
        .padding(.horizontal, 16)
    }
}
