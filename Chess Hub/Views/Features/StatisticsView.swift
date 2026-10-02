import SwiftUI
import Charts

struct StatisticsView: View {
    @Environment(PuzzleStore.self) private var store
    @State private var showResetConfirmation = false
    @State private var accuracyRange: AccuracyTimeRange = .day
    @State private var activityGranularity: ActivityGranularity = .day

    var body: some View {
        ZStack {
            DS.Colors.background.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: DS.Spacing.lg) {
                    OverallProgressCard(
                        solved: store.totalSolved,
                        total: store.totalPuzzles,
                        favorites: store.totalFavorites
                    )

                    ActivityCard(
                        granularity: $activityGranularity,
                        buckets: store.activity(granularity: activityGranularity)
                    )

                    AccuracyCard(
                        range: $accuracyRange,
                        stats: store.accuracy(in: accuracyRange),
                        hintsUsed: store.hintsUsed(in: accuracyRange)
                    )

                    ImmersiveModesCard(
                        arSolved: store.arSolvedCount,
                        widgetSolved: store.widgetSolvedCount
                    )

                    VStack(alignment: .leading, spacing: DS.Spacing.md) {
                        Text(String(localized: "statistics.byCategory"))
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(DS.Colors.textSecondary)
                            .padding(.horizontal, DS.Spacing.xs)

                        LazyVStack(spacing: DS.Spacing.sm) {
                            ForEach(PuzzleTheme.browsable) { theme in
                                CategoryStatRow(
                                    theme: theme,
                                    solved: store.solvedCount(forTheme: theme),
                                    total: store.totalCount(forTheme: theme)
                                )
                            }
                        }
                    }

                    ResetProgressButton(isDisabled: store.totalSolved == 0) {
                        showResetConfirmation = true
                    }
                    .padding(.top, DS.Spacing.sm)
                }
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.top, DS.Spacing.md)
                .padding(.bottom, DS.Spacing.xxxl)
            }
        }
        .navigationTitle(String(localized: "statistics.title"))
        .navigationBarTitleDisplayMode(.large)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .alert(
            String(localized: "statistics.resetProgress.title"),
            isPresented: $showResetConfirmation
        ) {
            Button(String(localized: "settings.cancel"), role: .cancel) { }
            Button(String(localized: "statistics.resetProgress.confirm"), role: .destructive) {
                store.resetProgress()
            }
        } message: {
            Text(String(localized: "statistics.resetProgress.message"))
        }
    }
}

// MARK: - Reset Progress Button

private struct ResetProgressButton: View {
    let isDisabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: DS.Spacing.sm) {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(size: 14, weight: .semibold))
                Text(String(localized: "statistics.resetProgress"))
                    .font(.system(size: 15, weight: .semibold))
            }
            .foregroundColor(isDisabled ? DS.Colors.textTertiary : DS.Colors.danger)
            .frame(maxWidth: .infinity)
            .padding(.vertical, DS.Spacing.md)
            .background(DS.Colors.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
            .overlay(
                RoundedRectangle(cornerRadius: DS.Radius.md)
                    .strokeBorder(
                        isDisabled ? DS.Colors.border : DS.Colors.danger.opacity(0.4),
                        lineWidth: 1
                    )
            )
        }
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.6 : 1)
    }
}

// MARK: - Overall Progress Card

private struct OverallProgressCard: View {
    let solved: Int
    let total: Int
    let favorites: Int

    private var progress: Double {
        guard total > 0 else { return 0 }
        return Double(solved) / Double(total)
    }

    private var percentText: String {
        let value = (progress * 1000).rounded(.down) / 10
        return String(format: "%.1f%%", value)
    }

    var body: some View {
        VStack(spacing: DS.Spacing.md) {
            HStack(alignment: .center, spacing: DS.Spacing.lg) {
                ZStack {
                    Circle()
                        .stroke(DS.Colors.border, lineWidth: 8)
                        .frame(width: 92, height: 92)
                    Circle()
                        .trim(from: 0, to: max(0.001, progress))
                        .stroke(
                            LinearGradient(
                                colors: [DS.Colors.goldLight, DS.Colors.gold],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            style: StrokeStyle(lineWidth: 8, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .frame(width: 92, height: 92)
                        .animation(.easeInOut(duration: 0.4), value: progress)
                    Text(percentText)
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundColor(DS.Colors.textPrimary)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(String(localized: "statistics.overall"))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(DS.Colors.textSecondary)
                    Text("\(solved) / \(total)")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundColor(DS.Colors.textPrimary)
                    Text(String(localized: "statistics.puzzlesSolved"))
                        .font(.system(size: 12))
                        .foregroundColor(DS.Colors.textTertiary)
                }

                Spacer()
            }

            Divider().background(DS.Colors.border)

            HStack(spacing: DS.Spacing.md) {
                StatChip(
                    icon: "checkmark.seal.fill",
                    tint: DS.Colors.success,
                    value: "\(solved)",
                    label: String(localized: "statistics.solved")
                )
                StatChip(
                    icon: "heart.fill",
                    tint: Color(hex: "#E07080"),
                    value: "\(favorites)",
                    label: String(localized: "statistics.favorites")
                )
                StatChip(
                    icon: "square.stack.3d.up.fill",
                    tint: DS.Colors.gold,
                    value: "\(total)",
                    label: String(localized: "statistics.total")
                )
            }
        }
        .padding(DS.Spacing.md)
        .background(DS.Colors.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.lg))
        .overlay(
            RoundedRectangle(cornerRadius: DS.Radius.lg)
                .strokeBorder(DS.Colors.border, lineWidth: 1)
        )
    }
}

// MARK: - Activity Card

private struct ActivityCard: View {
    @Binding var granularity: ActivityGranularity
    let buckets: [ActivityBucket]

    private var currentCount: Int { buckets.last?.count ?? 0 }

    /// Headroom above the tallest bar so its value annotation doesn't get
    /// clipped against the top of the plot area.
    private var yDomainUpperBound: Int {
        let maxCount = buckets.map(\.count).max() ?? 0
        guard maxCount > 0 else { return 1 }
        return Int(ceil(Double(maxCount) * 1.3))
    }

    private var periodLabel: String {
        switch granularity {
        case .day:   return String(localized: "statistics.activity.today", defaultValue: "Today")
        case .week:  return String(localized: "statistics.activity.thisWeek", defaultValue: "This week")
        case .month: return String(localized: "statistics.activity.thisMonth", defaultValue: "This month")
        }
    }

    private var axisFormat: Date.FormatStyle {
        switch granularity {
        case .day, .week: return .dateTime.day().month(.abbreviated)
        case .month:      return .dateTime.month(.abbreviated)
        }
    }

    private var visibleDomainLength: TimeInterval {
        switch granularity {
        case .day:   return 86_400 * 7
        case .week:  return 86_400 * 7 * 8
        case .month: return 86_400 * 30 * 6
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            HStack {
                Text(String(localized: "statistics.activity", defaultValue: "Activity"))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(DS.Colors.textSecondary)
                Spacer()
            }
            .padding(.horizontal, DS.Spacing.xs)

            VStack(spacing: DS.Spacing.md) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(periodLabel)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(DS.Colors.textSecondary)
                        Text("\(currentCount)")
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .foregroundColor(DS.Colors.textPrimary)
                        Text(String(localized: "statistics.puzzlesSolved"))
                            .font(.system(size: 12))
                            .foregroundColor(DS.Colors.textTertiary)
                    }
                    Spacer()
                }

                if buckets.isEmpty {
                    Text(String(localized: "statistics.activity.empty", defaultValue: "Solve a puzzle to start tracking your activity."))
                        .font(.system(size: 13))
                        .foregroundColor(DS.Colors.textTertiary)
                        .frame(maxWidth: .infinity, minHeight: 140)
                } else {
                    Chart(buckets) { bucket in
                        BarMark(
                            x: .value("Date", bucket.date, unit: granularity.calendarComponent),
                            y: .value("Solved", bucket.count)
                        )
                        .foregroundStyle(
                            LinearGradient(colors: [DS.Colors.goldLight, DS.Colors.gold], startPoint: .top, endPoint: .bottom)
                        )
                        .cornerRadius(4)
                        .annotation(position: .top, spacing: 4) {
                            if bucket.count > 0 {
                                Text("\(bucket.count)")
                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                    .foregroundColor(DS.Colors.textPrimary)
                            }
                        }
                    }
                    .chartXAxis {
                        AxisMarks(values: .stride(by: granularity.calendarComponent)) { value in
                            AxisGridLine().foregroundStyle(DS.Colors.border.opacity(0.4))
                            AxisValueLabel(centered: true) {
                                if let date = value.as(Date.self) {
                                    Text(date, format: axisFormat)
                                        .font(.system(size: 10))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.7)
                                        .foregroundColor(DS.Colors.textTertiary)
                                }
                            }
                        }
                    }
                    .chartYAxis(.hidden)
                    .chartYScale(domain: 0...yDomainUpperBound)
                    .chartScrollableAxes(.horizontal)
                    .chartXVisibleDomain(length: visibleDomainLength)
                    .chartScrollPosition(initialX: buckets.last?.date ?? Date())
                    .frame(height: 140)
                    .animation(.easeInOut(duration: 0.3), value: granularity)
                }

                Picker("", selection: $granularity) {
                    ForEach(ActivityGranularity.allCases) { option in
                        Text(option.displayName).tag(option)
                    }
                }
                .pickerStyle(.segmented)
            }
            .padding(DS.Spacing.md)
            .background(DS.Colors.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.lg))
            .overlay(
                RoundedRectangle(cornerRadius: DS.Radius.lg)
                    .strokeBorder(DS.Colors.border, lineWidth: 1)
            )
        }
    }
}

// MARK: - Accuracy Card

private struct AccuracyCard: View {
    @Binding var range: AccuracyTimeRange
    let stats: (correct: Int, total: Int)
    let hintsUsed: Int

    private var accuracy: Double {
        guard stats.total > 0 else { return 0 }
        return Double(stats.correct) / Double(stats.total)
    }

    private var percentText: String {
        guard stats.total > 0 else { return "—" }
        let value = (accuracy * 1000).rounded() / 10
        return String(format: "%.1f%%", value)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            HStack {
                Text(String(localized: "statistics.accuracy"))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(DS.Colors.textSecondary)
                Spacer()
            }
            .padding(.horizontal, DS.Spacing.xs)

            VStack(spacing: DS.Spacing.md) {
                HStack(alignment: .center, spacing: DS.Spacing.lg) {
                    ZStack {
                        Circle()
                            .stroke(DS.Colors.border, lineWidth: 8)
                            .frame(width: 92, height: 92)
                        Circle()
                            .trim(from: 0, to: max(0.001, accuracy))
                            .stroke(
                                LinearGradient(
                                    colors: [DS.Colors.success, DS.Colors.goldLight],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                style: StrokeStyle(lineWidth: 8, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                            .frame(width: 92, height: 92)
                            .animation(.easeInOut(duration: 0.4), value: accuracy)
                        Text(percentText)
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                            .foregroundColor(DS.Colors.textPrimary)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(range.displayName)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(DS.Colors.textSecondary)
                        Text("\(stats.correct) / \(stats.total)")
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .foregroundColor(DS.Colors.textPrimary)
                        Text(String(localized: "statistics.accuracy.correctMoves"))
                            .font(.system(size: 12))
                            .foregroundColor(DS.Colors.textTertiary)
                    }

                    Spacer()
                }

                HStack(spacing: DS.Spacing.sm) {
                    Image(systemName: "lightbulb.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(DS.Colors.gold)
                    Text(String(localized: "statistics.accuracy.hintsUsed", defaultValue: "Hints used"))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(DS.Colors.textSecondary)
                    Spacer()
                    Text("\(hintsUsed)")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundColor(DS.Colors.textPrimary)
                }
                .padding(.horizontal, DS.Spacing.md)
                .padding(.vertical, DS.Spacing.sm)
                .background(DS.Colors.surface)
                .clipShape(RoundedRectangle(cornerRadius: DS.Radius.sm))

                Picker("", selection: $range) {
                    ForEach(AccuracyTimeRange.allCases) { option in
                        Text(option.displayName).tag(option)
                    }
                }
                .pickerStyle(.segmented)
            }
            .padding(DS.Spacing.md)
            .background(DS.Colors.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.lg))
            .overlay(
                RoundedRectangle(cornerRadius: DS.Radius.lg)
                    .strokeBorder(DS.Colors.border, lineWidth: 1)
            )
        }
    }
}

// MARK: - Immersive Modes Card

private struct ImmersiveModesCard: View {
    let arSolved: Int
    let widgetSolved: Int

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            HStack {
                Text(String(localized: "statistics.immersive"))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(DS.Colors.textSecondary)
                Spacer()
            }
            .padding(.horizontal, DS.Spacing.xs)

            HStack(spacing: DS.Spacing.md) {
                ImmersiveModeTile(
                    icon: "arkit",
                    tint: DS.Colors.gold,
                    value: arSolved,
                    title: String(localized: "statistics.immersive.ar.title"),
                    subtitle: String(localized: "statistics.immersive.ar.subtitle")
                )
                ImmersiveModeTile(
                    icon: "square.grid.3x3.square",
                    tint: DS.Colors.success,
                    value: widgetSolved,
                    title: String(localized: "statistics.immersive.widget.title"),
                    subtitle: String(localized: "statistics.immersive.widget.subtitle")
                )
            }
        }
    }
}

private struct ImmersiveModeTile: View {
    let icon: String
    let tint: Color
    let value: Int
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            HStack(spacing: DS.Spacing.sm) {
                ZStack {
                    RoundedRectangle(cornerRadius: DS.Radius.sm)
                        .fill(tint.opacity(0.18))
                        .frame(width: 36, height: 36)
                    Image(systemName: icon)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(tint)
                }
                Spacer()
                Text("\(value)")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundColor(DS.Colors.textPrimary)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(DS.Colors.textPrimary)
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundColor(DS.Colors.textTertiary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DS.Spacing.md)
        .background(DS.Colors.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
        .overlay(
            RoundedRectangle(cornerRadius: DS.Radius.md)
                .strokeBorder(DS.Colors.border, lineWidth: 1)
        )
    }
}

// MARK: - Stat Chip

private struct StatChip: View {
    let icon: String
    let tint: Color
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(tint)
                Text(value)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundColor(DS.Colors.textPrimary)
            }
            Text(label)
                .font(.system(size: 11))
                .foregroundColor(DS.Colors.textTertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, DS.Spacing.sm)
        .background(DS.Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.sm))
    }
}

// MARK: - Category Stat Row

private struct CategoryStatRow: View {
    let theme: PuzzleTheme
    let solved: Int
    let total: Int

    private var progress: Double {
        guard total > 0 else { return 0 }
        return Double(solved) / Double(total)
    }

    var body: some View {
        VStack(spacing: DS.Spacing.sm) {
            HStack(spacing: DS.Spacing.md) {
                ZStack {
                    RoundedRectangle(cornerRadius: DS.Radius.sm)
                        .fill(LinearGradient(colors: theme.gradient, startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 40, height: 40)
                    Image(systemName: theme.icon)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(.white)
                }

                Text(theme.localizedName)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(DS.Colors.textPrimary)
                    .lineLimit(1)

                Spacer()

                Text("\(solved) / \(total)")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(theme.gradient[0])
            }

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(DS.Colors.border)
                        .frame(height: 6)
                    RoundedRectangle(cornerRadius: 3)
                        .fill(LinearGradient(colors: theme.gradient, startPoint: .leading, endPoint: .trailing))
                        .frame(width: proxy.size.width * progress, height: 6)
                        .animation(.easeInOut(duration: 0.4), value: progress)
                }
            }
            .frame(height: 6)
        }
        .padding(DS.Spacing.md)
        .background(DS.Colors.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
        .overlay(
            RoundedRectangle(cornerRadius: DS.Radius.md)
                .strokeBorder(DS.Colors.border, lineWidth: 1)
        )
    }
}

#Preview {
    NavigationStack {
        StatisticsView()
            .environment(PuzzleStore())
    }
    .preferredColorScheme(.dark)
}
