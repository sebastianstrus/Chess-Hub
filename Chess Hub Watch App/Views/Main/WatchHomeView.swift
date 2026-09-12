import SwiftUI

struct WatchHomeView: View {
    @Environment(PuzzleStore.self) private var store

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                dailyCard
                statsCard
                recentSection
            }
            .padding(.horizontal, 6)
            .padding(.top, 4)
            .padding(.bottom, 8)
        }
        .navigationTitle("Home")
    }

    @ViewBuilder
    private var dailyCard: some View {
        if let daily = store.dailyPuzzle {
            NavigationLink {
                WatchPuzzleSolverView(puzzle: daily)
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: store.isDailyPuzzleSolved ? "checkmark.circle.fill" : "star.circle.fill")
                        .foregroundStyle(store.isDailyPuzzleSolved ? DS.Colors.success : DS.Colors.gold)
                        .font(.system(size: 24))
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Daily Puzzle").font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(DS.Colors.textPrimary)
                        Text("Rating \(daily.rating)")
                            .font(.system(size: 11)).foregroundStyle(DS.Colors.textTertiary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .background(DS.Colors.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
        }
    }

    private var statsCard: some View {
        HStack(spacing: 6) {
            statCell(title: "Solved", value: "\(store.totalSolved)", color: DS.Colors.success)
            statCell(title: "Favs", value: "\(store.totalFavorites)", color: DS.Colors.danger)
        }
    }

    private func statCell(title: LocalizedStringKey, value: String, color: Color) -> some View {
        VStack(spacing: 1) {
            Text(value).font(.system(size: 18, weight: .bold, design: .rounded)).foregroundStyle(color)
            Text(title).font(.system(size: 10)).foregroundStyle(DS.Colors.textTertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(DS.Colors.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
    }

    @ViewBuilder
    private var recentSection: some View {
        let recent = Array(store.recentlySolved.prefix(5))
        if !recent.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text("Recent")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(DS.Colors.textTertiary)
                    .padding(.horizontal, 4)
                VStack(spacing: 4) {
                    ForEach(recent) { puzzle in
                        NavigationLink {
                            WatchPuzzleSolverView(puzzle: puzzle)
                        } label: {
                            HStack {
                                Text("#\(puzzle.id)").font(.system(size: 12, weight: .medium, design: .monospaced))
                                    .foregroundStyle(DS.Colors.textPrimary)
                                Spacer(minLength: 0)
                                Text("\(puzzle.rating)")
                                    .font(.system(size: 11)).foregroundStyle(puzzle.rating.difficultyColor)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                        .background(DS.Colors.surfaceElevated)
                        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.sm))
                    }
                }
            }
        }
    }
}
