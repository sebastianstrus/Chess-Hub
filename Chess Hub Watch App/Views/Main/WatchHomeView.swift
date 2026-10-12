import SwiftUI

struct WatchHomeView: View {
    @Environment(PuzzleStore.self) private var store
    @State private var appeared = false

    var body: some View {
        ZStack {
            LinearGradient(colors: [DS.Colors.gradientTop, DS.Colors.gradientBottom],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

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
        }
        .navigationTitle(L("Home"))
        .onAppear {
            withAnimation(.easeOut(duration: 0.45)) { appeared = true }
        }
    }

    @ViewBuilder
    private var dailyCard: some View {
        if let daily = store.dailyPuzzle {
            NavigationLink {
                WatchPuzzleSolverView(puzzle: daily)
            } label: {
                HStack(spacing: 8) {
                    ZStack {
                        RoundedRectangle(cornerRadius: DS.Radius.sm)
                            .fill(DS.Colors.surface)
                            .frame(width: 44, height: 44)
                            .overlay(
                                RoundedRectangle(cornerRadius: DS.Radius.sm)
                                    .strokeBorder(store.isDailyPuzzleSolved ? DS.Colors.success.opacity(0.5) : DS.Colors.gold.opacity(0.4), lineWidth: 1)
                            )
                        StaticChessBoard(fen: daily.fen, flipped: !daily.playerIsWhite)
                            .frame(width: 36, height: 36)
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                    }
                    .frame(width: 44, height: 44)

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 3) {
                            Text(L("DAILY PUZZLE"))
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(DS.Colors.gold)
                                .tracking(1.2)
                            if store.isDailyPuzzleSolved {
                                Image(systemName: "checkmark.seal.fill")
                                    .font(.system(size: 9))
                                    .foregroundStyle(DS.Colors.success)
                            }
                        }
                        Text(L("Puzzle #\(daily.id)"))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(DS.Colors.textPrimary)
                            .lineLimit(1)
                        Text(store.isDailyPuzzleSolved ? L("Completed") : L("Rating \(daily.rating)"))
                            .font(.system(size: 10))
                            .foregroundStyle(store.isDailyPuzzleSolved ? DS.Colors.success : daily.rating.difficultyColor)
                    }
                    Spacer(minLength: 0)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(DS.Colors.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
                .overlay(
                    RoundedRectangle(cornerRadius: DS.Radius.md)
                        .strokeBorder(
                            LinearGradient(colors: [DS.Colors.goldLight.opacity(0.5), DS.Colors.goldDark.opacity(0.15)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing),
                            lineWidth: 1
                        )
                )
                .shadow(color: DS.Colors.gold.opacity(0.15), radius: 6, y: 2)
            }
            .buttonStyle(.plain)
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 6)
        } else if store.isLoading {
            HStack(spacing: 8) {
                ProgressView().tint(DS.Colors.gold)
                Text(L("Loading…"))
                    .font(.system(size: 12))
                    .foregroundStyle(DS.Colors.textTertiary)
                Spacer(minLength: 0)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(DS.Colors.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
            .overlay(RoundedRectangle(cornerRadius: DS.Radius.md).strokeBorder(DS.Colors.border, lineWidth: 1))
        }
    }

    private var statsCard: some View {
        HStack(spacing: 6) {
            statCell(icon: "checkmark.circle.fill", value: "\(store.totalSolved)", title: L("Solved"), tint: DS.Colors.success)
            statCell(icon: "heart.fill", value: "\(store.totalFavorites)", title: L("Favs"), tint: DS.Colors.danger)
        }
        .opacity(appeared ? 1 : 0)
        .offset(y: appeared ? 0 : 6)
    }

    private func statCell(icon: String, value: String, title: String, tint: Color) -> some View {
        VStack(spacing: 3) {
            HStack(spacing: 3) {
                Image(systemName: icon).font(.system(size: 9)).foregroundStyle(tint)
                Text(value).font(.system(size: 17, weight: .bold, design: .rounded)).foregroundStyle(DS.Colors.textPrimary)
            }
            Text(title).font(.system(size: 9, weight: .medium)).foregroundStyle(DS.Colors.textTertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(DS.Colors.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
        .overlay(RoundedRectangle(cornerRadius: DS.Radius.md).strokeBorder(DS.Colors.border, lineWidth: 1))
    }

    @ViewBuilder
    private var recentSection: some View {
        let recent = Array(store.recentlySolved.prefix(10))
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 4) {
                Text(L("RECENT"))
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(DS.Colors.gold)
                    .tracking(1.2)
                Rectangle()
                    .fill(LinearGradient(colors: [DS.Colors.gold.opacity(0.4), .clear], startPoint: .leading, endPoint: .trailing))
                    .frame(height: 1)
            }
            .padding(.horizontal, 4)

            if recent.isEmpty {
                EmptyRecentCard()
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(recent) { puzzle in
                            NavigationLink {
                                WatchPuzzleSolverView(puzzle: puzzle)
                            } label: {
                                RecentPuzzleCard(puzzle: puzzle)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 4)
                }
            }
        }
        .opacity(appeared ? 1 : 0)
    }
}

// MARK: - Recent Puzzle Card

private struct RecentPuzzleCard: View {
    let puzzle: Puzzle

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                RoundedRectangle(cornerRadius: DS.Radius.sm)
                    .fill(DS.Colors.surface)
                    .frame(width: 64, height: 64)
                    .overlay(
                        RoundedRectangle(cornerRadius: DS.Radius.sm)
                            .strokeBorder(
                                LinearGradient(colors: [DS.Colors.success.opacity(0.55), DS.Colors.success.opacity(0.15)],
                                               startPoint: .topLeading, endPoint: .bottomTrailing),
                                lineWidth: 1
                            )
                    )
                StaticChessBoard(fen: puzzle.fen, flipped: !puzzle.playerIsWhite)
                    .frame(width: 56, height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
            }
            .frame(width: 64, height: 64)
            .overlay(alignment: .bottomTrailing) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(DS.Colors.success)
                    .background(Circle().fill(DS.Colors.surface))
                    .offset(x: 2, y: 2)
            }
            Text("#\(puzzle.id)")
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(DS.Colors.textPrimary)
                .lineLimit(1)
            Text("\(puzzle.rating)")
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(puzzle.rating.difficultyColor)
        }
        .frame(width: 68)
    }
}

// MARK: - Empty Recent Card

private struct EmptyRecentCard: View {
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "checkmark.circle")
                .font(.system(size: 22))
                .foregroundStyle(DS.Colors.success.opacity(0.5))
            Text(L("Solve your first puzzle to see it here"))
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(DS.Colors.textTertiary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .padding(.horizontal, 10)
        .background(DS.Colors.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
        .overlay(RoundedRectangle(cornerRadius: DS.Radius.md).strokeBorder(DS.Colors.border, lineWidth: 1))
    }
}
