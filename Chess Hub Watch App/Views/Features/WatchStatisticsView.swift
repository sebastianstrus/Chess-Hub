import SwiftUI

struct WatchStatisticsView: View {
    @Environment(PuzzleStore.self) private var store
    @State private var accuracyRange: AccuracyTimeRange = .day
    @State private var showResetConfirm = false

    private var progress: Double {
        guard store.totalPuzzles > 0 else { return 0 }
        return Double(store.totalSolved) / Double(store.totalPuzzles)
    }

    private var accuracyStats: (correct: Int, total: Int) {
        store.accuracy(in: accuracyRange)
    }

    private var accuracyValue: Double {
        guard accuracyStats.total > 0 else { return 0 }
        return Double(accuracyStats.correct) / Double(accuracyStats.total)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                Text(String(localized: "statistics.title"))
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(DS.Colors.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                overallCard
                accuracyCard
                categoryList
                resetButton
            }
            .padding(.horizontal, 6)
            .padding(.top, 4)
            .padding(.bottom, 12)
        }
        .alert(
            String(localized: "statistics.resetProgress.title"),
            isPresented: $showResetConfirm
        ) {
            Button(String(localized: "settings.cancel"), role: .cancel) { }
            Button(String(localized: "statistics.resetProgress.confirm"), role: .destructive) {
                store.resetProgress()
            }
        } message: {
            Text(String(localized: "statistics.resetProgress.message"))
        }
    }

    private var overallCard: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle()
                    .stroke(DS.Colors.border, lineWidth: 5)
                    .frame(width: 64, height: 64)
                Circle()
                    .trim(from: 0, to: max(0.001, progress))
                    .stroke(
                        LinearGradient(
                            colors: [DS.Colors.goldLight, DS.Colors.gold],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        style: StrokeStyle(lineWidth: 5, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .frame(width: 64, height: 64)
                    .animation(.easeInOut(duration: 0.4), value: progress)
                Text(String(format: "%.0f%%", progress * 100))
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(DS.Colors.textPrimary)
            }

            Text("\(store.totalSolved) / \(store.totalPuzzles)")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(DS.Colors.textPrimary)
            Text(String(localized: "statistics.puzzlesSolved"))
                .font(.system(size: 10))
                .foregroundStyle(DS.Colors.textTertiary)
        }
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(DS.Colors.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
    }

    private var accuracyCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(String(localized: "statistics.accuracy"))
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(DS.Colors.textTertiary)

            HStack(spacing: 8) {
                ZStack {
                    Circle()
                        .stroke(DS.Colors.border, lineWidth: 4)
                        .frame(width: 44, height: 44)
                    Circle()
                        .trim(from: 0, to: max(0.001, accuracyValue))
                        .stroke(
                            LinearGradient(
                                colors: [DS.Colors.success, DS.Colors.goldLight],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            style: StrokeStyle(lineWidth: 4, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .frame(width: 44, height: 44)
                        .animation(.easeInOut(duration: 0.4), value: accuracyValue)
                    Text(accuracyStats.total > 0 ? String(format: "%.0f%%", accuracyValue * 100) : "—")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(DS.Colors.textPrimary)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text("\(accuracyStats.correct) / \(accuracyStats.total)")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(DS.Colors.textPrimary)
                    Text(accuracyRange.displayName)
                        .font(.system(size: 10))
                        .foregroundStyle(DS.Colors.textTertiary)
                }
                Spacer(minLength: 0)
            }

            Picker(selection: $accuracyRange) {
                ForEach(AccuracyTimeRange.allCases) { r in
                    Text(r.displayName).tag(r)
                }
            } label: {
                Text(String(localized: "statistics.accuracy.period")).font(.system(size: 11))
            }
            .pickerStyle(.navigationLink)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DS.Colors.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
    }

    private var categoryList: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(String(localized: "statistics.byCategory"))
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(DS.Colors.textTertiary)
                .padding(.horizontal, 4)

            VStack(spacing: 4) {
                ForEach(PuzzleTheme.browsable) { theme in
                    categoryRow(theme: theme)
                }
            }
        }
    }

    private func categoryRow(theme: PuzzleTheme) -> some View {
        let solved = store.solvedCount(forTheme: theme)
        let total = store.totalCount(forTheme: theme)
        let progress = total > 0 ? Double(solved) / Double(total) : 0

        return VStack(spacing: 4) {
            HStack(spacing: 6) {
                ZStack {
                    RoundedRectangle(cornerRadius: 5)
                        .fill(LinearGradient(colors: theme.gradient,
                                             startPoint: .topLeading,
                                             endPoint: .bottomTrailing))
                        .frame(width: 22, height: 22)
                    Image(systemName: theme.icon)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white)
                }
                Text(theme.localizedName)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(DS.Colors.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Text("\(solved)/\(total)")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(theme.gradient[0])
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2).fill(DS.Colors.border).frame(height: 3)
                    RoundedRectangle(cornerRadius: 2)
                        .fill(LinearGradient(colors: theme.gradient, startPoint: .leading, endPoint: .trailing))
                        .frame(width: proxy.size.width * progress, height: 3)
                }
            }
            .frame(height: 3)
        }
        .padding(8)
        .background(DS.Colors.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.sm))
    }

    private var resetButton: some View {
        Button(role: .destructive) {
            showResetConfirm = true
        } label: {
            HStack {
                Image(systemName: "arrow.counterclockwise").font(.system(size: 12))
                Text(String(localized: "statistics.resetProgress")).font(.system(size: 12, weight: .semibold))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
        .disabled(store.totalSolved == 0)
        .opacity(store.totalSolved == 0 ? 0.4 : 1)
    }
}
