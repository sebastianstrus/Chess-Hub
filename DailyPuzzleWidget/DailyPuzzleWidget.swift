//
//  DailyPuzzleWidget.swift
//  DailyPuzzleWidget
//
//  Created by Sebastian Strus on 2026-08-05.
//

import WidgetKit
import SwiftUI
import AppIntents
import UIKit

// MARK: - Timeline Provider

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> DailyPuzzleEntry {
        DailyPuzzleEntry(date: Date(), snapshot: DailyPuzzleEntry.samplePuzzle, isSolved: false, theme: currentTheme(), pieceSet: currentPieceSet(), progress: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (DailyPuzzleEntry) -> Void) {
        completion(currentEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DailyPuzzleEntry>) -> Void) {
        let finalEntry = currentEntry()
        // Refresh at the next midnight so a fresh daily puzzle appears
        // without the user having to open the app.
        let nextMidnight = Calendar.current.nextDate(
            after: Date(),
            matching: DateComponents(hour: 0, minute: 0),
            matchingPolicy: .nextTime
        ) ?? Date().addingTimeInterval(60 * 60)

        // When the last intent applied both a user move and an opponent
        // response, emit an extra "user-move-only" entry first so SwiftUI
        // can animate that move on its own — otherwise a captured piece
        // gets dropped from the ID map before the widget re-renders and
        // its animation disappears with it.
        if let intermediate = intermediateEntry(from: finalEntry) {
            let sequencedFinal = DailyPuzzleEntry(
                date: intermediate.date.addingTimeInterval(0.28),
                snapshot: finalEntry.snapshot,
                isSolved: finalEntry.isSolved,
                theme: finalEntry.theme,
                pieceSet: finalEntry.pieceSet,
                progress: finalEntry.progress
            )
            completion(Timeline(entries: [intermediate, sequencedFinal], policy: .after(nextMidnight)))
            return
        }

        completion(Timeline(entries: [finalEntry], policy: .after(nextMidnight)))
    }

    private func currentEntry() -> DailyPuzzleEntry {
        let snapshot = SharedStorage.readDailyPuzzle()
        // Only mark solved when today's daily flow was completed today, not
        // when the underlying puzzle happens to be in the global solved set.
        let solved = snapshot != nil && SharedStorage.isDailySolvedToday()
        // Only surface progress for the current daily puzzle so a stale
        // entry from yesterday's puzzle doesn't render onto today's board.
        var progress = SharedStorage.readWidgetPuzzleProgress()
        if let snap = snapshot, let existing = progress, existing.puzzleId != snap.id {
            progress = nil
        }
        // No progress yet — either the very first render or just after a
        // "solve again" reset. Seed it so the opponent's leading move gets
        // the same animated entrance `intermediateEntry(from:)` gives the
        // opponent's mid-puzzle response below.
        if progress == nil, let snap = snapshot, snap.moves != nil {
            progress = WidgetPuzzleEngine.loadOrInitProgress()?.0
        }
        return DailyPuzzleEntry(date: Date(), snapshot: snapshot, isSolved: solved, theme: currentTheme(), pieceSet: currentPieceSet(), progress: progress)
    }

    /// Synthesizes an "intermediate" entry showing the board after the
    /// user's most recent move but before the opponent's response. Returns
    /// nil when no fresh intermediate snapshot is available.
    private func intermediateEntry(from final: DailyPuzzleEntry) -> DailyPuzzleEntry? {
        guard let progress = final.progress,
              let fen = progress.intermediateFEN,
              let ids = progress.intermediatePieceIDBySquare,
              let expiresAt = progress.intermediateExpiresAt,
              Date() < expiresAt else { return nil }

        var intermediateProgress = progress
        intermediateProgress.currentFEN = fen
        intermediateProgress.pieceIDBySquare = ids
        intermediateProgress.lastMoveFrom = progress.intermediateLastMoveFrom
        intermediateProgress.lastMoveTo = progress.intermediateLastMoveTo
        intermediateProgress.opponentMoveTo = nil
        intermediateProgress.intermediateFEN = nil
        intermediateProgress.intermediatePieceIDBySquare = nil
        intermediateProgress.intermediateLastMoveFrom = nil
        intermediateProgress.intermediateLastMoveTo = nil
        intermediateProgress.intermediateExpiresAt = nil

        return DailyPuzzleEntry(
            date: Date(),
            snapshot: final.snapshot,
            isSolved: false,
            theme: final.theme,
            pieceSet: final.pieceSet,
            progress: intermediateProgress
        )
    }

    private func currentTheme() -> WidgetBoardTheme {
        WidgetBoardTheme(rawValue: SharedStorage.readBoardTheme() ?? "") ?? .wood
    }

    private func currentPieceSet() -> WidgetPieceSet {
        WidgetPieceSet(rawValue: SharedStorage.readPieceSet() ?? "") ?? .cburnett
    }
}

// MARK: - Entry

struct DailyPuzzleEntry: TimelineEntry {
    let date: Date
    let snapshot: DailyPuzzleSnapshot?
    let isSolved: Bool
    let theme: WidgetBoardTheme
    let pieceSet: WidgetPieceSet
    let progress: WidgetPuzzleProgress?

    static let samplePuzzle = DailyPuzzleSnapshot(
        id: "sample",
        fen: "r1bqkbnr/pppp1ppp/2n5/4p3/2B1P3/5N2/PPPP1PPP/RNBQK2R w KQkq - 0 1",
        rating: 1500,
        playerIsWhite: true,
        date: Date(),
        moves: nil,
        themes: ["fork", "middlegame", "advantage"]
    )
}

// MARK: - Board Theme (mirrors DS.BoardTheme in the main app)

enum WidgetBoardTheme: String {
    case classic, wood, walnut, blue, tournament, midnight

    var lightSquare: Color {
        switch self {
        case .classic:    return Color(red: 0.933, green: 0.933, blue: 0.824) // #EEEED2
        case .wood:       return Color(red: 0.941, green: 0.851, blue: 0.710) // #F0D9B5
        case .walnut:     return Color(red: 0.863, green: 0.780, blue: 0.631) // #DCC7A1
        case .blue:       return Color(red: 0.851, green: 0.886, blue: 0.918) // #D9E2EA
        case .tournament: return Color(red: 0.910, green: 0.898, blue: 0.816) // #E8E5D0
        case .midnight:   return Color(red: 0.796, green: 0.835, blue: 0.882) // #CBD5E1
        }
    }

    var darkSquare: Color {
        switch self {
        case .classic:    return Color(red: 0.463, green: 0.588, blue: 0.337) // #769656
        case .wood:       return Color(red: 0.710, green: 0.533, blue: 0.388) // #B58863
        case .walnut:     return Color(red: 0.545, green: 0.420, blue: 0.290) // #8B6B4A
        case .blue:       return Color(red: 0.420, green: 0.557, blue: 0.678) // #6B8EAD
        case .tournament: return Color(red: 0.357, green: 0.463, blue: 0.325) // #5B7653
        case .midnight:   return Color(red: 0.290, green: 0.333, blue: 0.408) // #4A5568
        }
    }
}

// MARK: - Piece Set (mirrors DS.PieceSet in the main app)

enum WidgetPieceSet: String {
    case cburnett, merida, kosal, kaneo, chessnut, celtic, fantasy, rhosgfx

    // Asset name for a piece in this set, using the namespaced folder
    // layout under Pieces/ in the widget's asset catalog.
    func assetName(colorChar: String, typeChar: String) -> String {
        "\(rawValue)/\(colorChar)\(typeChar)"
    }
}

// MARK: - Entry View

struct DailyPuzzleWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    // Content margins are disabled at the configuration level so the large
    // interactive board can go edge-to-edge; we reapply the system default
    // for the small/medium layouts here to keep them visually unchanged.
    @Environment(\.widgetContentMargins) private var contentMargins
    var entry: Provider.Entry

    var body: some View {
        Group {
            switch family {
            case .systemSmall:
                smallLayout
                    .padding(contentMargins)
                    .widgetURL(SharedStorage.dailyPuzzleDeepLink)
            case .systemLarge:
                // The large widget is fully interactive — no widgetURL so
                // that taps hit the per-square Buttons instead of opening
                // the app. Once solved, a full-area `Link` overlay on top of
                // the board opens the daily puzzle deep link (see largeLayout).
                largeLayout
            case .systemExtraLarge:
                // iPad's largest Home Screen widget size — available since
                // iOS 14, so unlike `.systemExtraLargePortrait` below it
                // doesn't need an availability check. Apple fixes this
                // family to a landscape shape on iPad's Home Screen (there's
                // no portrait variant there — only iPhone, Mac, and
                // visionOS offer `.systemExtraLargePortrait`), so it gets
                // its own side-by-side layout rather than reusing the
                // portrait `extraLargeLayout` stack.
                extraLargeLandscapeLayout
            default:
                // `.systemExtraLargePortrait` only gained iPhone Home Screen
                // support in iOS 27, so it can't be a `case` in this switch
                // on a target with a 26.0 deployment minimum — matching on
                // it directly would require the whole switch to be
                // version-gated. Comparing inside `if #available` instead
                // keeps the small/medium/large cases available on iOS 26.
                if #available(iOS 27.0, *), family == .systemExtraLargePortrait {
                    extraLargeLayout
                } else {
                    mediumLayout
                        .padding(contentMargins)
                        .widgetURL(SharedStorage.dailyPuzzleDeepLink)
                }
            }
        }
    }

    // MARK: Small

    private var smallLayout: some View {
        Group {
            if let snapshot = entry.snapshot {
                WidgetChessBoard(fen: snapshot.fen, flipped: !snapshot.playerIsWhite, theme: entry.theme, pieceSet: entry.pieceSet)
                    .aspectRatio(1, contentMode: .fit)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(entry.isSolved ? 3 : 0)
                    .overlay {
                        if entry.isSolved {
                            RoundedRectangle(cornerRadius: 3)
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [Color.green, Color.green.opacity(0.55)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 2
                                )
                        }
                    }
            } else {
                emptyState
            }
        }
    }

    // MARK: Large (interactive)
    //
    // Full-bleed board — the widget's default content margins are disabled
    // so the board can extend to the edges. A header row above shows whose
    // turn it is and how many moves the user needs to find, mirroring
    // `PuzzleSolverView`'s status banner.
    private var largeLayout: some View {
        Group {
            if let snapshot = entry.snapshot, snapshot.moves != nil {
                VStack(spacing: 2) {
                    Group {
                        if entry.isSolved {
                            solvedHeader
                        } else {
                            largeHeader(for: snapshot)
                        }
                    }
                    .padding(.horizontal, contentMargins.leading)
                    .padding(.top, 4)
                    InteractiveWidgetChessBoard(
                        snapshot: snapshot,
                        progress: entry.progress,
                        theme: entry.theme,
                        pieceSet: entry.pieceSet,
                        isSolved: entry.isSolved
                    )
                    .aspectRatio(1, contentMode: .fit)
                    // Constant padding keeps the board frame identical
                    // between solved/unsolved so pieces don't reposition
                    // on the final move (which caused a visible flicker).
                    .padding(3)
                    .overlay {
                        // Always render the border and toggle opacity —
                        // conditionally adding the overlay would force
                        // WidgetKit to cross-fade the whole widget.
                        RoundedRectangle(cornerRadius: 4)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [Color.green, Color.green.opacity(0.55)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 2
                            )
                            .opacity(entry.isSolved ? 1 : 0)
                    }
                    .overlay {
                        // Once solved, overlay a full-area `Link` on top of
                        // the board so a tap opens the daily puzzle deep
                        // link, matching the small/medium widgets. The Link
                        // is only inserted in the solved state — WidgetKit
                        // extracts every Link as an always-active tap target
                        // regardless of `allowsHitTesting`, so keeping it
                        // permanently in the hierarchy would intercept taps
                        // during solving. Because the interior per-square
                        // Buttons stay identical across states (the ForEach
                        // never swaps view types), only this single overlay
                        // toggles — which doesn't cause the whole-board
                        // teardown that the old Button↔Link swap did.
                        if entry.isSolved {
                            Link(destination: SharedStorage.dailyPuzzleDeepLink) {
                                Rectangle()
                                    .fill(Color.clear)
                                    .contentShape(Rectangle())
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 12)
                }
            } else {
                // Fall back to a plain deep-link if no interactive data yet.
                emptyState
                    .padding(contentMargins)
                    .widgetURL(SharedStorage.dailyPuzzleDeepLink)
            }
        }
    }

    private func largeHeader(for snapshot: DailyPuzzleSnapshot) -> some View {
        let playerMovesCount = (snapshot.moves?.count ?? 0) / 2
        return HStack(spacing: 8) {
            Image(systemName: snapshot.playerIsWhite ? "circle.fill" : "circle")
                .font(.system(size: 14))
                .foregroundStyle(snapshot.playerIsWhite ? Color.white : Color.white.opacity(0.5))
            Text(snapshot.playerIsWhite
                 ? WL("White to move")
                 : WL("Black to move"))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
            Spacer()
            HStack(spacing: 4) {
                Image(systemName: "arrow.forward.circle.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.widgetGold)
                Text(WL("Find \(playerMovesCount) move\(playerMovesCount == 1 ? "" : "s")"))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.7))
            }
            resetButton
        }
    }

    // Shown in place of `largeHeader` once the daily puzzle has been solved.
    // Matches the default header's height so the board doesn't shift when
    // the widget transitions to the solved state.
    private var solvedHeader: some View {
        HStack(spacing: 8) {
            ZStack {
                Circle()
                    .fill(Color.green)
                    .frame(width: 14, height: 14)
                Image(systemName: "checkmark")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(.white)
            }
            Text(WL("Puzzle solved!"))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
            Spacer()
            resetButton
        }
    }

    // MARK: Again button
    //
    // Resets today's daily puzzle so it can be solved again — clears the
    // interactive board back to its starting position and the "solved
    // today" flag, in this widget, every other widget size, and the app.
    // Icon-only by design (mirrors the compact header controls elsewhere
    // in the interactive widgets).
    private var resetButton: some View {
        resetButton(iconSize: 12, dimension: 22)
    }

    private func resetButton(iconSize: CGFloat, dimension: CGFloat) -> some View {
        Button(intent: ResetDailyPuzzleIntent()) {
            Image(systemName: "arrow.counterclockwise")
                .font(.system(size: iconSize, weight: .semibold))
                .foregroundStyle(.white.opacity(0.75))
                .frame(width: dimension, height: dimension)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(WL("Solve again"))
    }

    // MARK: Extra Large Portrait (interactive)
    //
    // Combines the medium widget's info panel (top) with the large widget's
    // full-bleed interactive board (bottom) — this size is tall enough to
    // fit both without cramming either. Used for iPhone's
    // `.systemExtraLargePortrait` Home Screen size (iOS 27+). iPad's
    // `.systemExtraLarge` is a fixed landscape shape instead — see
    // `extraLargeLandscapeLayout` below.
    private var extraLargeLayout: some View {
        Group {
            if let snapshot = entry.snapshot, snapshot.moves != nil {
                VStack(spacing: 10) {
                    extraLargeHeader(for: snapshot)
                        .padding(.horizontal, contentMargins.leading)
                        .padding(.top, 20)
                    InteractiveWidgetChessBoard(
                        snapshot: snapshot,
                        progress: entry.progress,
                        theme: entry.theme,
                        pieceSet: entry.pieceSet,
                        isSolved: entry.isSolved
                    )
                    .aspectRatio(1, contentMode: .fit)
                    // Constant padding keeps the board frame identical
                    // between solved/unsolved so pieces don't reposition
                    // on the final move (see `largeLayout`'s equivalent).
                    .padding(3)
                    .overlay {
                        RoundedRectangle(cornerRadius: 4)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [Color.green, Color.green.opacity(0.55)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 2
                            )
                            .opacity(entry.isSolved ? 1 : 0)
                    }
                    .overlay {
                        // Once solved, a full-area `Link` opens the daily
                        // puzzle deep link — see `largeLayout` for why this
                        // stays out of the view hierarchy until solved.
                        if entry.isSolved {
                            Link(destination: SharedStorage.dailyPuzzleDeepLink) {
                                Rectangle()
                                    .fill(Color.clear)
                                    .contentShape(Rectangle())
                            }
                        }
                    }
                    // Width-only flexibility — no `maxHeight: .infinity`
                    // here, otherwise this row would swallow all leftover
                    // vertical space and push `themesRow` far below the
                    // board instead of right after it.
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 12)

                    if let themes = snapshot.themes, !themes.isEmpty {
                        themesRow(themes)
                            .padding(.horizontal, 12)
                    }

                    solveInAppLink
                        .padding(.horizontal, 12)
                        .padding(.bottom, 12)

                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            } else {
                emptyState
                    .padding(contentMargins)
                    .widgetURL(SharedStorage.dailyPuzzleDeepLink)
            }
        }
    }

    // MARK: Extra Large Landscape (interactive, iPad Home Screen)
    //
    // iPad fixes `.systemExtraLarge` to a wide, short frame — stacking the
    // board above an info panel (like `extraLargeLayout`) would letterbox
    // the square board with empty gutters on either side. Instead the
    // board sits on the left sized to the available height, with the
    // header, themes, and app link filling the remaining width on the
    // right.
    private var extraLargeLandscapeLayout: some View {
        Group {
            if let snapshot = entry.snapshot, snapshot.moves != nil {
                HStack(alignment: .top, spacing: 16) {
                    InteractiveWidgetChessBoard(
                        snapshot: snapshot,
                        progress: entry.progress,
                        theme: entry.theme,
                        pieceSet: entry.pieceSet,
                        isSolved: entry.isSolved
                    )
                    .aspectRatio(1, contentMode: .fit)
                    // Constant padding keeps the board frame identical
                    // between solved/unsolved so pieces don't reposition
                    // on the final move (see `largeLayout`'s equivalent).
                    .padding(3)
                    .overlay {
                        RoundedRectangle(cornerRadius: 4)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [Color.green, Color.green.opacity(0.55)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 2
                            )
                            .opacity(entry.isSolved ? 1 : 0)
                    }
                    .overlay {
                        // Once solved, a full-area `Link` opens the daily
                        // puzzle deep link — see `largeLayout` for why this
                        // stays out of the view hierarchy until solved.
                        if entry.isSolved {
                            Link(destination: SharedStorage.dailyPuzzleDeepLink) {
                                Rectangle()
                                    .fill(Color.clear)
                                    .contentShape(Rectangle())
                            }
                        }
                    }
                    .frame(maxHeight: .infinity)
                    .padding(.leading, 12)
                    .padding(.vertical, 12)

                    VStack(alignment: .leading, spacing: 12) {
                        extraLargeLandscapeHeader(for: snapshot)

                        if let themes = snapshot.themes, !themes.isEmpty {
                            // `.systemExtraLarge` is a different fixed height
                            // on an iPad mini than on a 13" iPad, so the row
                            // budget can't be a constant — measure the actual
                            // space left between the header and the "Solve
                            // in App" button and derive how many rows fit
                            // (up to 3) from that. This GeometryReader is the
                            // sole flexible sibling in this VStack (no Spacer
                            // alongside it), so it reliably receives all of
                            // that leftover space to measure.
                            GeometryReader { geo in
                                themesRow(themes, maxRows: Self.themeRowsThatFit(in: geo.size.height))
                            }
                        } else {
                            Spacer(minLength: 0)
                        }

                        solveInAppLink
                    }
                    .padding(.trailing, 12)
                    .padding(.vertical, 20)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                emptyState
                    .padding(contentMargins)
                    .widgetURL(SharedStorage.dailyPuzzleDeepLink)
            }
        }
    }

    // Stacked vertically (rather than `extraLargeHeader`'s two-column
    // layout) since the landscape layout gives this header a narrow
    // column alongside the board, not the full widget width.
    private func extraLargeLandscapeHeader(for snapshot: DailyPuzzleSnapshot) -> some View {
        let playerMovesCount = (snapshot.moves?.count ?? 0) / 2
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(WL("DAILY PUZZLE"))
                    .font(.system(size: 13, weight: .bold))
                    .tracking(1.4)
                    .foregroundStyle(Color.widgetGold)
                if entry.isSolved {
                    solvedDot
                }
                Spacer()
                resetButton(iconSize: 18, dimension: 34)
            }
            Text(WL("Puzzle #\(snapshot.id)"))
                .font(.system(size: 20, weight: .semibold))
                .lineLimit(1)
                .foregroundStyle(.white)
            HStack(spacing: 5) {
                Image(systemName: "star.fill")
                    .font(.system(size: 13))
                Text("\(snapshot.rating)")
                    .font(.system(size: 16, weight: .semibold))
            }
            .foregroundStyle(Color.widgetGold)
            Text(snapshot.playerIsWhite
                 ? WL("White to move")
                 : WL("Black to move"))
                .font(.system(size: 16))
                .lineLimit(1)
                .foregroundStyle(.white.opacity(0.7))
            if entry.isSolved {
                Text(WL("Puzzle solved!"))
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white.opacity(0.7))
            } else {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.forward.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(Color.widgetGold)
                    Text(WL("Find \(playerMovesCount) move\(playerMovesCount == 1 ? "" : "s")"))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white.opacity(0.7))
                }
            }
        }
    }

    // MARK: Themes row (extra large only)
    //
    // Unlike `PuzzleSolverView.themesRow` (which wraps capsules onto as many
    // rows as needed), this card has a fixed height budget, so themes are
    // kept to `maxRows` rows (1 by default). Since capsule widths vary with
    // each theme's label, how many fit can't be known ahead of time —
    // `themesFitting` measures the actual text width of each label against
    // the card's available width and truncates with a "+N" capsule on the
    // final row once more themes would overflow.

    private func themesRow(_ themes: [String], maxRows: Int = 1) -> some View {
        let rowHeight: CGFloat = 22
        let rowSpacing: CGFloat = 6
        return VStack(alignment: .leading, spacing: 6) {
            Text(WL("Themes"))
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Color.widgetTextSecondary)

            GeometryReader { geo in
                let fitting = Self.themesFitting(themes, in: geo.size.width, maxRows: maxRows)
                VStack(alignment: .leading, spacing: rowSpacing) {
                    ForEach(Array(fitting.rows.enumerated()), id: \.offset) { rowIndex, row in
                        HStack(spacing: 6) {
                            ForEach(row, id: \.self) { theme in
                                themeCapsule(theme.localizedPuzzleThemeName)
                            }
                            if rowIndex == fitting.rows.count - 1 && fitting.remaining > 0 {
                                themeCapsule("+\(fitting.remaining)")
                            }
                        }
                    }
                }
            }
            .frame(height: CGFloat(maxRows) * rowHeight + CGFloat(maxRows - 1) * rowSpacing)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.widgetSurfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.widgetBorder, lineWidth: 1))
    }

    private func themeCapsule(_ label: String) -> some View {
        Text(label)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(Color.widgetTextTertiary)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color.widgetSurfaceElevated)
            .clipShape(Capsule())
            .overlay(Capsule().strokeBorder(Color.widgetBorder, lineWidth: 1))
            .fixedSize()
    }

    /// Derives how many theme rows (up to `maxRows`) fit within
    /// `availableHeight`, the measured space between the header and the
    /// "Solve in App" button. `reserved` approximates the themes card's own
    /// non-row chrome: the "Themes" title line, the spacing below it, and
    /// the card's top/bottom padding.
    private static func themeRowsThatFit(in availableHeight: CGFloat, maxRows: Int = 3) -> Int {
        let rowHeight: CGFloat = 22
        let rowSpacing: CGFloat = 6
        let reserved: CGFloat = 40
        let availableForRows = availableHeight - reserved
        guard availableForRows > 0 else { return 1 }
        let rows = Int((availableForRows + rowSpacing) / (rowHeight + rowSpacing))
        return max(1, min(maxRows, rows))
    }

    /// Packs `themes` into up to `maxRows` rows of capsules that each fit
    /// within `width`, reserving room on the final row for a trailing "+N"
    /// capsule whenever themes are left over so that indicator itself never
    /// overflows.
    private static func themesFitting(_ themes: [String], in width: CGFloat, maxRows: Int) -> (rows: [[String]], remaining: Int) {
        let spacing: CGFloat = 6
        var rows: [[String]] = []
        var index = 0

        while rows.count < maxRows && index < themes.count {
            let isLastRow = rows.count == maxRows - 1
            var rowThemes: [String] = []
            var usedWidth: CGFloat = 0

            while index < themes.count {
                let theme = themes[index]
                let capsuleWidth = Self.capsuleWidth(for: theme.localizedPuzzleThemeName)
                let prefixSpacing = rowThemes.isEmpty ? 0 : spacing
                let projectedWidth = usedWidth + prefixSpacing + capsuleWidth

                // Only the final row needs to leave room for a trailing
                // "+N" badge — earlier rows simply wrap overflow to the
                // next row instead.
                let remainingAfterThis = themes.count - index - 1
                let reserveForBadge = (isLastRow && remainingAfterThis > 0)
                    ? spacing + Self.capsuleWidth(for: "+\(remainingAfterThis)")
                    : 0

                guard projectedWidth + reserveForBadge <= width else { break }
                rowThemes.append(theme)
                usedWidth = projectedWidth
                index += 1
            }

            // Guarantee forward progress even if a single capsule is wider
            // than the available row width, so we never loop forever.
            if rowThemes.isEmpty {
                rowThemes.append(themes[index])
                index += 1
            }
            rows.append(rowThemes)
        }

        return (rows, themes.count - index)
    }

    /// Measures a capsule's rendered width for the theme label font plus
    /// its fixed horizontal padding (8pt leading + 8pt trailing).
    private static func capsuleWidth(for label: String) -> CGFloat {
        let font = UIFont.systemFont(ofSize: 11, weight: .medium)
        let textWidth = (label as NSString).size(withAttributes: [.font: font]).width
        return ceil(textWidth) + 16
    }

    // MARK: Solve in app (extra large only)
    //
    // Always-visible deep link so the user can jump into the full app from
    // the extra-large widget even before the puzzle is solved, reusing the
    // same `dailyPuzzleDeepLink` the solved-state board overlay and the
    // small/medium `widgetURL` already open.
    private var solveInAppLink: some View {
        Link(destination: SharedStorage.dailyPuzzleDeepLink) {
            HStack(spacing: 6) {
                Image(systemName: "arrow.up.forward.app")
                    .font(.system(size: 12, weight: .semibold))
                Text(WL("Solve in App"))
                    .font(.system(size: 13, weight: .semibold))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(Color.widgetGold.opacity(0.85))
            .clipShape(RoundedRectangle(cornerRadius: 10))
        }
    }

    private func extraLargeHeader(for snapshot: DailyPuzzleSnapshot) -> some View {
        let playerMovesCount = (snapshot.moves?.count ?? 0) / 2
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Text(WL("DAILY PUZZLE"))
                            .font(.system(size: 13, weight: .bold))
                            .tracking(1.4)
                            .foregroundStyle(Color.widgetGold)
                        if entry.isSolved {
                            solvedDot
                        }
                    }
                    Text(WL("Puzzle #\(snapshot.id)"))
                        .font(.system(size: 20, weight: .semibold))
                        .lineLimit(1)
                        .foregroundStyle(.white)
                }
                Spacer()
                HStack(spacing: 5) {
                    Image(systemName: "star.fill")
                        .font(.system(size: 13))
                    Text("\(snapshot.rating)")
                        .font(.system(size: 16, weight: .semibold))
                }
                .foregroundStyle(Color.widgetGold)
                resetButton(iconSize: 18, dimension: 34)
            }
            // A full-width sibling row (not nested in the column above) so
            // the trailing Spacer can push "Find N moves"/"Puzzle solved!"
            // all the way to the right edge instead of wrapping inside the
            // narrow left column.
            HStack(spacing: 6) {
                Text(snapshot.playerIsWhite
                     ? WL("White to move")
                     : WL("Black to move"))
                    .font(.system(size: 16))
                    .lineLimit(1)
                    .foregroundStyle(.white.opacity(0.7))
                Spacer()
                if entry.isSolved {
                    Text(WL("Puzzle solved!"))
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.white.opacity(0.7))
                } else {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.forward.circle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(Color.widgetGold)
                        Text(WL("Find \(playerMovesCount) move\(playerMovesCount == 1 ? "" : "s")"))
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.white.opacity(0.7))
                    }
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                }
            }
        }
    }

    // MARK: Medium
    private var mediumLayout: some View {
        HStack(spacing: 12) {
            if let snapshot = entry.snapshot {
                WidgetChessBoard(fen: snapshot.fen, flipped: !snapshot.playerIsWhite, theme: entry.theme, pieceSet: entry.pieceSet)
                    .aspectRatio(1, contentMode: .fit)
                    .frame(maxHeight: .infinity)
                    .padding(entry.isSolved ? 3 : 0)
                    .overlay {
                        if entry.isSolved {
                            RoundedRectangle(cornerRadius: 3)
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [Color.green, Color.green.opacity(0.55)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 2
                                )
                        }
                    }

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Text(WL("DAILY PUZZLE"))
                            .font(.system(size: 10, weight: .bold))
                            .tracking(1.2)
                            .foregroundStyle(Color.widgetGold)
                        if entry.isSolved {
                            solvedDot
                        }
                    }
                    Text(WL("Puzzle #\(snapshot.id)"))
                        .font(.system(size: 14, weight: .semibold))
                        .lineLimit(1)
                        .foregroundStyle(.white)
                    Text(snapshot.playerIsWhite
                         ? WL("White to move")
                         : WL("Black to move"))
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.7))
                    HStack(spacing: 4) {
                        Image(systemName: "star.fill")
                            .font(.system(size: 10))
                        Text("\(snapshot.rating)")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(Color.widgetGold)
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                emptyState
            }
        }
    }

    // MARK: Pieces

    private var solvedDot: some View {
        ZStack {
            Circle()
                .fill(Color.green)
                .frame(width: 14, height: 14)
            Image(systemName: "checkmark")
                .font(.system(size: 8, weight: .bold))
                .foregroundStyle(.white)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 6) {
            Image(systemName: "square.grid.3x3")
                .font(.system(size: 28))
                .foregroundStyle(.secondary)
            Text(WL("Open Chess Hub"))
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Interactive Widget Chess Board
//
// Renders the current puzzle position and wires each square to a
// `TapSquareIntent`. Board is flipped when the player is black so the
// user's pieces sit at the bottom, matching `LiveChessBoardView`.

struct InteractiveWidgetChessBoard: View {
    let snapshot: DailyPuzzleSnapshot
    let progress: WidgetPuzzleProgress?
    let theme: WidgetBoardTheme
    let pieceSet: WidgetPieceSet
    let isSolved: Bool

    private var flipped: Bool { !snapshot.playerIsWhite }

    private var displayFEN: String {
        // If we have live progress state, render that. Otherwise show the
        // opponent's setup position by pre-applying the first move so the
        // widget never starts stuck on a "wrong side to move" position.
        if let progress { return progress.currentFEN }
        if let moves = snapshot.moves, !moves.isEmpty {
            return WidgetPuzzleEngine.apply(uci: moves[0], to: snapshot.fen)
        }
        return snapshot.fen
    }

    private let files: [Character] = ["a","b","c","d","e","f","g","h"]

    private func algebraic(row: Int, col: Int) -> String {
        // row 0 is top of the screen.
        let fileIdx = flipped ? (7 - col) : col
        let rank = flipped ? (row + 1) : (8 - row)
        return "\(files[fileIdx])\(rank)"
    }

    // Chess boards are always laid out a→h left to right, even when
    // the interface language is right-to-left (Arabic, Hebrew, Urdu).
    var body: some View {
        boardBody
            .environment(\.layoutDirection, .leftToRight)
    }

    @ViewBuilder
    private var boardBody: some View {
        let pieces = WidgetPuzzleEngine.parsePlacement(displayFEN)
        let selected = progress?.selectedSquare
        let lastFrom = progress?.lastMoveFrom
        let lastTo = progress?.lastMoveTo
        let pendingFrom = progress?.pendingPromotionFrom
        let pendingTo = progress?.pendingPromotionTo
        let legalDestinations: Set<String> = {
            guard let selected, !isSolved, pendingTo == nil else { return [] }
            return Set(WidgetPuzzleEngine.legalDestinations(from: selected, in: displayFEN))
        }()
        let checkSquare = WidgetPuzzleEngine.kingInCheckSquare(in: displayFEN)

        ZStack {
        VStack(spacing: 0) {
            ForEach(0..<8, id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(0..<8, id: \.self) { col in
                        let sq = algebraic(row: row, col: col)
                        let isLight = (row + col).isMultiple(of: 2)
                        let base = isLight ? theme.lightSquare : theme.darkSquare
                        let color = squareColor(
                            base: base,
                            isLight: isLight,
                            square: sq,
                            selected: selected,
                            lastFrom: lastFrom,
                            lastTo: lastTo
                        )
                        let labelColor: Color = isLight ? theme.darkSquare : theme.lightSquare
                        let fileChar = String(sq.prefix(1))
                        let rankChar = String(sq.suffix(1))
                        let isLegalDest = legalDestinations.contains(sq)
                        let isCapture = isLegalDest && pieces[sq] != nil
                        let squareContent = ZStack {
                            Rectangle().fill(color)

                            // Piece images are drawn in a separate overlay
                            // (see `pieceLayer`) so SwiftUI can animate
                            // `.position()` when a piece moves between
                            // squares.

                            // Legal-move indicator (dot for empty squares,
                            // ring for captures) — mirrors the marker style
                            // used in the main app's `LiveChessBoardView`.
                            if isLegalDest {
                                GeometryReader { g in
                                    let s = min(g.size.width, g.size.height)
                                    if isCapture {
                                        Circle()
                                            .strokeBorder(Color.widgetGold.opacity(0.75),
                                                          lineWidth: s * 0.10)
                                            .frame(width: s * 0.92, height: s * 0.92)
                                            .position(x: g.size.width / 2,
                                                      y: g.size.height / 2)
                                    } else {
                                        Circle()
                                            .fill(Color.widgetGold.opacity(0.55))
                                            .frame(width: s * 0.30, height: s * 0.30)
                                            .position(x: g.size.width / 2,
                                                      y: g.size.height / 2)
                                    }
                                }
                                .allowsHitTesting(false)
                            }

                            if col == 0 {
                                Text(rankChar)
                                    .font(.system(size: 8, weight: .bold))
                                    .foregroundStyle(labelColor)
                                    .padding(.leading, 2)
                                    .padding(.top, 1)
                                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                            }
                            if row == 7 {
                                Text(fileChar)
                                    .font(.system(size: 8, weight: .bold))
                                    .foregroundStyle(labelColor)
                                    .padding(.trailing, 2)
                                    .padding(.bottom, 1)
                                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .contentShape(Rectangle())

                        // Always render as `Button(intent:)` — never swap to
                        // `Link` on the solved state, because tearing down 64
                        // square subviews to insert Links caused a visible
                        // whole-board flicker on the final move. `TapSquareIntent`
                        // is a no-op once solved; opening the app in the
                        // solved state is handled by the full-area Link
                        // overlay applied on top of the board (see below).
                        Button(intent: TapSquareIntent(square: sq)) {
                            squareContent
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }

            if let checkSquare {
                checkGlowLayer(square: checkSquare)
                    .id(checkSquare)
                    .transition(.opacity)
            }

            pieceLayer(pieces: pieces)

            if let pendingFrom, let pendingTo, !isSolved {
                promotionPickerLayer(from: pendingFrom, to: pendingTo)
            }
        }
    }

    // MARK: - Piece layer
    //
    // Renders every piece as an absolute-positioned view with a stable
    // identity from `progress.pieceIDBySquare`. When an intent updates the
    // position, the same piece view keeps its ID but its `.position(x:y:)`
    // changes — SwiftUI interpolates the transition, producing a slide
    // animation between the source and destination squares.

    @ViewBuilder
    private func pieceLayer(pieces: [String: Character]) -> some View {
        GeometryReader { geo in
            let sq = min(geo.size.width, geo.size.height) / 8
            let idMap = resolvedIDMap(for: pieces)
            let entries: [(id: Int, square: String, piece: Character)] = pieces.compactMap { sq, piece in
                guard let id = idMap[sq] else { return nil }
                return (id, sq, piece)
            }
            ForEach(entries, id: \.id) { entry in
                if let name = assetName(for: entry.piece) {
                    let (row, col) = displayRowCol(for: entry.square)
                    Image(name)
                        .resizable()
                        .scaledToFit()
                        .padding(1)
                        .frame(width: sq, height: sq)
                        .position(x: CGFloat(col) * sq + sq / 2,
                                  y: CGFloat(row) * sq + sq / 2)
                        .animation(.easeInOut(duration: 0.28), value: entry.square)
                        .transition(.opacity.animation(.easeInOut(duration: 0.2)))
                }
            }
        }
        .allowsHitTesting(false)
    }

    /// Returns the persisted piece-ID map when one exists, otherwise
    /// synthesizes a stable map by hashing each occupied square. This
    /// covers the very first render (before any intent has run and seeded
    /// `pieceIDBySquare`) so the board isn't blank on install.
    private func resolvedIDMap(for pieces: [String: Character]) -> [String: Int] {
        if let existing = progress?.pieceIDBySquare, !existing.isEmpty {
            return existing
        }
        var m: [String: Int] = [:]
        var i = 0
        for sq in pieces.keys.sorted() {
            m[sq] = i
            i += 1
        }
        return m
    }

    // MARK: - Check glow
    //
    // Board-level overlay so the glow can spill onto neighboring squares
    // (matches `LiveChessBoardView.checkGlowLayer`). Uses `.allowsHitTesting(false)`
    // so per-square Buttons underneath still receive taps.

    @ViewBuilder
    private func checkGlowLayer(square: String) -> some View {
        GeometryReader { geo in
            let sq = min(geo.size.width, geo.size.height) / 8
            let (row, col) = displayRowCol(for: square)
            RadialGradient(
                colors: [
                    Color.red.opacity(0.75),
                    Color.red.opacity(0.45),
                    Color.red.opacity(0.0)
                ],
                center: .center,
                startRadius: sq * 0.05,
                endRadius: sq * 0.72
            )
            .frame(width: sq * 1.5, height: sq * 1.5)
            .blendMode(.multiply)
            .position(x: CGFloat(col) * sq + sq / 2,
                      y: CGFloat(row) * sq + sq / 2)
        }
        .allowsHitTesting(false)
    }

    // MARK: - Promotion picker
    //
    // Matches `LiveChessBoardView.promotionPickerLayer` — dims the board and
    // shows Queen / Knight / Rook / Bishop stacked into the board from the
    // promotion edge. Tapping the dimmed area cancels via `CancelPromotionIntent`;
    // tapping a piece completes the move via `PromoteIntent`.

    private static let promotionKinds: [(kind: String, code: String)] = [
        ("Q", "q"), ("N", "n"), ("R", "r"), ("B", "b")
    ]

    @ViewBuilder
    private func promotionPickerLayer(from: String, to: String) -> some View {
        GeometryReader { geo in
            let sq = min(geo.size.width, geo.size.height) / 8
            let (destRow, destCol) = displayRowCol(for: to)
            let dir = destRow == 0 ? 1 : -1
            let playerColor = snapshot.playerIsWhite ? "w" : "b"

            ZStack(alignment: .topLeading) {
                Button(intent: CancelPromotionIntent()) {
                    Color.black.opacity(0.55)
                        .frame(width: geo.size.width, height: geo.size.height)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                ForEach(0..<Self.promotionKinds.count, id: \.self) { i in
                    let entry = Self.promotionKinds[i]
                    let row = destRow + i * dir
                    Button(intent: PromoteIntent(kind: entry.code)) {
                        ZStack {
                            Circle()
                                .fill(Color.white)
                                .shadow(color: .black.opacity(0.35), radius: 4, x: 0, y: 2)
                            Image(pieceSet.assetName(colorChar: playerColor, typeChar: entry.kind))
                                .resizable()
                                .scaledToFit()
                                .padding(sq * 0.08)
                        }
                        .frame(width: sq * 0.94, height: sq * 0.94)
                    }
                    .buttonStyle(.plain)
                    .position(x: CGFloat(destCol) * sq + sq / 2,
                              y: CGFloat(row) * sq + sq / 2)
                }
            }
        }
    }

    private func displayRowCol(for square: String) -> (row: Int, col: Int) {
        guard square.count == 2,
              let first = square.first,
              let fileIdx = files.firstIndex(of: first),
              let rank = Int(String(square.suffix(1))) else {
            return (0, 0)
        }
        let col = flipped ? (7 - fileIdx) : fileIdx
        let row = flipped ? (rank - 1) : (8 - rank)
        return (row, col)
    }

    private func squareColor(
        base: Color,
        isLight: Bool,
        square: String,
        selected: String?,
        lastFrom: String?,
        lastTo: String?
    ) -> Color {
        if square == selected {
            return isLight ? Color(red: 0.965, green: 0.965, blue: 0.412) : Color(red: 0.733, green: 0.800, blue: 0.267)
        }
        if square == lastFrom || square == lastTo {
            return isLight ? Color(red: 0.804, green: 0.820, blue: 0.431) : Color(red: 0.667, green: 0.667, blue: 0.267)
        }
        return base
    }

    private func assetName(for ch: Character) -> String? {
        let color: String = ch.isUppercase ? "w" : "b"
        let kind: String
        switch Character(ch.lowercased()) {
        case "k": kind = "K"
        case "q": kind = "Q"
        case "r": kind = "R"
        case "b": kind = "B"
        case "n": kind = "N"
        case "p": kind = "P"
        default: return nil
        }
        return pieceSet.assetName(colorChar: color, typeChar: kind)
    }
}

// MARK: - Widget Chess Board (uses the same piece assets as the app)

struct WidgetChessBoard: View {
    let fen: String
    let flipped: Bool
    let theme: WidgetBoardTheme
    let pieceSet: WidgetPieceSet

    // Chess boards are always laid out a→h left to right, even when
    // the interface language is right-to-left (Arabic, Hebrew, Urdu).
    var body: some View {
        boardBody
            .environment(\.layoutDirection, .leftToRight)
    }

    @ViewBuilder
    private var boardBody: some View {
        GeometryReader { geo in
            let sq = geo.size.width / 8
            let pieces = parseFEN(fen)
            ZStack(alignment: .topLeading) {
                ForEach(0..<64, id: \.self) { idx in
                    let row = idx / 8
                    let col = idx % 8
                    Rectangle()
                        .fill((row + col).isMultiple(of: 2) ? theme.lightSquare : theme.darkSquare)
                        .frame(width: sq, height: sq)
                        .position(x: CGFloat(col) * sq + sq / 2,
                                  y: CGFloat(row) * sq + sq / 2)
                }
                ForEach(Array(pieces.enumerated()), id: \.offset) { index, name in
                    if let name = name {
                        let row = flipped ? (7 - index / 8) : (index / 8)
                        let col = flipped ? (7 - index % 8) : (index % 8)
                        Image(name)
                            .resizable()
                            .scaledToFit()
                            .frame(width: sq, height: sq)
                            .position(x: CGFloat(col) * sq + sq / 2,
                                      y: CGFloat(row) * sq + sq / 2)
                    }
                }
            }
        }
    }

    /// Returns a 64-entry board where each cell is the asset name
    /// (e.g. "cburnett/wP") or nil for empty squares.
    private func parseFEN(_ fen: String) -> [String?] {
        var board: [String?] = []
        guard let placement = fen.split(separator: " ").first else {
            return Array(repeating: nil, count: 64)
        }
        for row in placement.split(separator: "/") {
            for char in row {
                if let digit = char.wholeNumberValue {
                    board.append(contentsOf: Array(repeating: nil, count: digit))
                } else {
                    board.append(assetName(for: char))
                }
            }
        }
        while board.count < 64 { board.append(nil) }
        return board
    }

    private func assetName(for char: Character) -> String? {
        let color = char.isUppercase ? "w" : "b"
        let kind: String
        switch char.lowercased() {
        case "k": kind = "K"
        case "q": kind = "Q"
        case "r": kind = "R"
        case "b": kind = "B"
        case "n": kind = "N"
        case "p": kind = "P"
        default: return nil
        }
        return pieceSet.assetName(colorChar: color, typeChar: kind)
    }
}

// MARK: - Colors

extension Color {
    /// Matches the gold accent used across the app.
    static let widgetGold = Color(red: 0.83, green: 0.68, blue: 0.21)
    /// Matches `DS.Colors.surfaceElevated` (#18181F).
    static let widgetSurfaceElevated = Color(red: 0.094, green: 0.094, blue: 0.122)
    /// Matches `DS.Colors.border` (#2A2A35).
    static let widgetBorder = Color(red: 0.165, green: 0.165, blue: 0.208)
    /// Matches `DS.Colors.textSecondary` (#8A8790).
    static let widgetTextSecondary = Color(red: 0.541, green: 0.529, blue: 0.565)
    /// Matches `DS.Colors.textTertiary` (#555260).
    static let widgetTextTertiary = Color(red: 0.333, green: 0.322, blue: 0.376)
}

// MARK: - String helpers

extension String {
    func camelCaseToWords() -> String {
        var result = ""
        var previous: Unicode.Scalar?
        for scalar in unicodeScalars {
            if let prev = previous {
                let prevIsLower = CharacterSet.lowercaseLetters.contains(prev)
                let prevIsLetter = CharacterSet.letters.contains(prev)
                let prevIsDigit = CharacterSet.decimalDigits.contains(prev)
                let currIsUpper = CharacterSet.uppercaseLetters.contains(scalar)
                let currIsLetter = CharacterSet.letters.contains(scalar)
                let currIsDigit = CharacterSet.decimalDigits.contains(scalar)

                if (prevIsLower && currIsUpper)
                    || (prevIsLetter && currIsDigit)
                    || (prevIsDigit && currIsLetter) {
                    result += " "
                }
            }
            result += String(scalar)
            previous = scalar
        }
        return result.capitalized
    }

    /// Localized, human-readable name for a raw puzzle theme tag (as found in
    /// `DailyPuzzleSnapshot.themes`). Mirrors the main app's
    /// `PuzzleTheme`/`rawThemeTagDisplayNames` mapping in
    /// Chess Hub/Models/PuzzleTheme.swift — kept in sync manually since this
    /// widget extension target can't see that file's types directly. Falls
    /// back to `camelCaseToWords()` for any tag not yet in the table.
    var localizedPuzzleThemeName: String {
        let key = Self.puzzleThemeTagDisplayNames[self] ?? camelCaseToWords()
        return String(localized: String.LocalizationValue(key), bundle: SharedStorage.localizationBundle)
    }

    private static let puzzleThemeTagDisplayNames: [String: String] = [
        "advancedPawn":      "Advanced Pawn",
        "advantage":         "Advantage",
        "anastasiaMate":     "Anastasia's Mate",
        "arabianMate":       "Arabian Mate",
        "attackingF2F7":     "Attacking f2/f7",
        "attraction":        "Attraction",
        "backRankMate":      "Back Rank Mate",
        "balestraMate":      "Balestra Mate",
        "bishopEndgame":     "Bishop Endgame",
        "blindSwineMate":    "Blind Swine Mate",
        "bodenMate":         "Boden's Mate",
        "capturingDefender": "Capturing the Defender",
        "castling":          "Castling",
        "clearance":         "Clearance",
        "collinearMove":     "Collinear Move",
        "cornerMate":        "Corner Mate",
        "crushing":          "Crushing",
        "defensiveMove":     "Defensive Move",
        "deflection":        "Deflection",
        "discoveredAttack":  "Discovered Attack",
        "discoveredCheck":   "Discovered Check",
        "doubleBishopMate":  "Double Bishop Mate",
        "doubleCheck":       "Double Check",
        "dovetailMate":      "Dovetail Mate",
        "enPassant":         "En Passant",
        "endgame":           "Endgame",
        "epauletteMate":     "Epaulette Mate",
        "equality":          "Equality",
        "exposedKing":       "Exposed King",
        "fork":              "Fork",
        "hangingPiece":      "Hanging Piece",
        "hookMate":          "Hook Mate",
        "interference":      "Interference",
        "intermezzo":        "Intermezzo",
        "killBoxMate":       "Kill Box Mate",
        "kingsideAttack":    "Kingside Attack",
        "knightEndgame":     "Knight Endgame",
        "long":              "Long",
        "master":            "Master Game",
        "masterVsMaster":    "Master vs Master",
        "mate":              "Checkmate",
        "mateIn1":           "Mate in 1",
        "mateIn2":           "Mate in 2",
        "mateIn3":           "Mate in 3",
        "mateIn4":           "Mate in 4",
        "mateIn5":           "Mate in 5",
        "middlegame":        "Middlegame",
        "morphysMate":       "Morphy's Mate",
        "oneMove":           "One Move",
        "opening":           "Opening",
        "operaMate":         "Opera Mate",
        "pawnEndgame":       "Pawn Endgame",
        "pillsburysMate":    "Pillsbury's Mate",
        "pin":               "Pin",
        "promotion":         "Promotion",
        "queenEndgame":      "Queen Endgame",
        "queenRookEndgame":  "Queen & Rook Endgame",
        "queensideAttack":   "Queenside Attack",
        "quietMove":         "Quiet Move",
        "rookEndgame":       "Rook Endgame",
        "sacrifice":         "Sacrifice",
        "short":             "Short",
        "skewer":            "Skewer",
        "smotheredMate":     "Smothered Mate",
        "superGM":           "Super GM",
        "swallowstailMate":  "Swallow's Tail Mate",
        "trappedPiece":      "Trapped Piece",
        "triangleMate":      "Triangle Mate",
        "underPromotion":    "Underpromotion",
        "veryLong":          "Very Long",
        "vukovicMate":       "Vukovic Mate",
        "xRayAttack":        "X-Ray Attack",
        "zugzwang":          "Zugzwang",
    ]
}

// MARK: - Widget Configuration

struct DailyPuzzleWidget: Widget {
    let kind: String = "DailyPuzzleWidget"
    
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            DailyPuzzleWidgetEntryView(entry: entry)
                .environment(\.layoutDirection, SharedStorage.localizationLayoutDirection)
                .containerBackground(for: .widget) {
                    LinearGradient(
                        colors: [Color(red: 0.10, green: 0.10, blue: 0.12),
                                 Color(red: 0.05, green: 0.05, blue: 0.07)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                }
        }
        .configurationDisplayName(Text("Daily Puzzle"))
        .description(Text("Solve today's chess puzzle. Tap to open."))
        .supportedFamilies(supportedFamilies)
        .contentMarginsDisabled()
    }

    /// `.systemExtraLarge` (iPad's largest Home Screen size) has been
    /// available since iOS 14, so it's listed unconditionally — iPhone
    /// simply never offers it. `.systemExtraLargePortrait` only gained
    /// iPhone Home Screen support in iOS 27 — declaring it on iOS 26 would
    /// offer a size the system can't actually place there, so it's added
    /// conditionally instead.
    private var supportedFamilies: [WidgetFamily] {
        var families: [WidgetFamily] = [.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge]
        if #available(iOS 27.0, *) {
            families.append(.systemExtraLargePortrait)
        }
        return families
    }
}

// MARK: - Preview

#Preview(as: .systemSmall) {
    DailyPuzzleWidget()
} timeline: {
    DailyPuzzleEntry(date: .now, snapshot: DailyPuzzleEntry.samplePuzzle, isSolved: false, theme: .wood, pieceSet: .cburnett, progress: nil)
    DailyPuzzleEntry(date: .now, snapshot: DailyPuzzleEntry.samplePuzzle, isSolved: true, theme: .wood, pieceSet: .cburnett, progress: nil)
}

#Preview(as: .systemMedium) {
    DailyPuzzleWidget()
} timeline: {
    DailyPuzzleEntry(date: .now, snapshot: DailyPuzzleEntry.samplePuzzle, isSolved: false, theme: .wood, pieceSet: .cburnett, progress: nil)
}

#Preview(as: .systemLarge) {
    DailyPuzzleWidget()
} timeline: {
    DailyPuzzleEntry(date: .now, snapshot: DailyPuzzleEntry.samplePuzzle, isSolved: false, theme: .wood, pieceSet: .cburnett, progress: nil)
}

#Preview(as: .systemExtraLarge) {
    DailyPuzzleWidget()
} timeline: {
    DailyPuzzleEntry(date: .now, snapshot: DailyPuzzleEntry.samplePuzzle, isSolved: false, theme: .wood, pieceSet: .cburnett, progress: nil)
}

@available(iOS 27.0, *)
#Preview(as: .systemExtraLargePortrait) {
    DailyPuzzleWidget()
} timeline: {
    DailyPuzzleEntry(date: .now, snapshot: DailyPuzzleEntry.samplePuzzle, isSolved: false, theme: .wood, pieceSet: .cburnett, progress: nil)
}
