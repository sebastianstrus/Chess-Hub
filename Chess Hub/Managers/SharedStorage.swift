import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif

// MARK: - Shared Storage (App Group)
//
// Read/write helpers for data shared between the main app and the
// DailyPuzzleWidget extension via an App Group container.

enum SharedStorage {
    static let appGroupID = "group.com.sebastianstrus.chesspuzzles"

    static let dailyPuzzleKey = "sharedDailyPuzzle"
    static let solvedIDsKey = "solvedPuzzleIDs"
    static let dailyPuzzleSolvedDateKey = "dailyPuzzleSolvedDate"
    static let boardThemeKey = "sharedBoardTheme"
    static let pieceSetKey = "sharedPieceSet"
    static let languageCodeKey = "sharedLanguageCode"
    static let widgetSolvedCountKey = "widgetSolvedCount"
    /// Timestamp of the most recent "solve again" reset triggered from the
    /// interactive widget's again-button. Tracked separately from
    /// `dailyPuzzleSolvedDateKey` because a reset must be able to move the
    /// solved state backward (to unsolved), which a plain "more recent date
    /// wins" comparison can't express.
    static let dailyPuzzleResetAtKey = "dailyPuzzleResetAt"

    static let deepLinkScheme = "chesshub"
    static let dailyPuzzleDeepLink = URL(string: "chesshub://daily-puzzle")!

    static var defaults: UserDefaults {
        UserDefaults(suiteName: appGroupID) ?? .standard
    }

    // MARK: Daily puzzle snapshot

    static func writeDailyPuzzle(_ snapshot: DailyPuzzleSnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults.set(data, forKey: dailyPuzzleKey)
    }

    static func readDailyPuzzle() -> DailyPuzzleSnapshot? {
        guard let data = defaults.data(forKey: dailyPuzzleKey) else { return nil }
        return try? JSONDecoder().decode(DailyPuzzleSnapshot.self, from: data)
    }

    // MARK: Solved state

    static func isSolved(_ id: String) -> Bool {
        let ids = defaults.stringArray(forKey: solvedIDsKey) ?? []
        return ids.contains(id)
    }

    static func writeSolvedIDs(_ ids: Set<String>) {
        defaults.set(Array(ids), forKey: solvedIDsKey)
    }

    static func readSolvedIDs() -> Set<String> {
        Set(defaults.stringArray(forKey: solvedIDsKey) ?? [])
    }

    // MARK: Daily solved date

    /// The date (start of day) on which the current daily puzzle was solved,
    /// or nil if today's daily has not been solved yet. Tracked separately
    /// from the global solved set so re-appearances of an already-solved
    /// puzzle in the daily rotation don't appear pre-solved.
    static func writeDailySolvedDate(_ date: Date?) {
        if let date {
            defaults.set(date, forKey: dailyPuzzleSolvedDateKey)
        } else {
            defaults.removeObject(forKey: dailyPuzzleSolvedDateKey)
        }
    }

    static func readDailySolvedDate() -> Date? {
        defaults.object(forKey: dailyPuzzleSolvedDateKey) as? Date
    }

    static func isDailySolvedToday() -> Bool {
        guard let solved = readDailySolvedDate() else { return false }
        return Calendar.current.isDate(solved, inSameDayAs: Date())
    }

    // MARK: Daily puzzle reset signal

    /// Written by the widget's again-button when the user resets today's
    /// daily puzzle. The app compares this against its own last-seen reset
    /// timestamp to know whether to revert its local solved state too.
    static func writeDailyPuzzleResetAt(_ date: Date) {
        defaults.set(date, forKey: dailyPuzzleResetAtKey)
    }

    static func readDailyPuzzleResetAt() -> Date? {
        defaults.object(forKey: dailyPuzzleResetAtKey) as? Date
    }

    // MARK: Board theme

    static func writeBoardTheme(_ rawValue: String) {
        defaults.set(rawValue, forKey: boardThemeKey)
    }

    static func readBoardTheme() -> String? {
        defaults.string(forKey: boardThemeKey)
    }

    // MARK: Piece set

    static func writePieceSet(_ rawValue: String) {
        defaults.set(rawValue, forKey: pieceSetKey)
    }

    static func readPieceSet() -> String? {
        defaults.string(forKey: pieceSetKey)
    }

    // MARK: Language

    /// Mirrors `LanguageManager`'s selected language code into the App
    /// Group so the widget extension (a separate process, with its own
    /// locale caching) can follow the in-app language picker instead of
    /// falling back to the system locale.
    static func writeLanguageCode(_ code: String) {
        defaults.set(code, forKey: languageCodeKey)
    }

    // MARK: Widget interactive progress

    static let widgetPuzzleProgressKey = "widgetPuzzleProgress"

    static func writeWidgetPuzzleProgress(_ progress: WidgetPuzzleProgress?) {
        if let progress {
            if let data = try? JSONEncoder().encode(progress) {
                defaults.set(data, forKey: widgetPuzzleProgressKey)
            }
        } else {
            defaults.removeObject(forKey: widgetPuzzleProgressKey)
        }
    }

    static func readWidgetPuzzleProgress() -> WidgetPuzzleProgress? {
        guard let data = defaults.data(forKey: widgetPuzzleProgressKey) else { return nil }
        return try? JSONDecoder().decode(WidgetPuzzleProgress.self, from: data)
    }

    // MARK: Widget solved counter

    /// Total number of times the interactive daily-puzzle widget has been
    /// used to solve a puzzle. Written by the widget extension, read by
    /// the app for display in statistics.
    static func readWidgetSolvedCount() -> Int {
        defaults.integer(forKey: widgetSolvedCountKey)
    }

    static func writeWidgetSolvedCount(_ count: Int) {
        defaults.set(count, forKey: widgetSolvedCountKey)
    }

    static func incrementWidgetSolvedCount() {
        let current = defaults.integer(forKey: widgetSolvedCountKey)
        defaults.set(current + 1, forKey: widgetSolvedCountKey)
    }

    // MARK: Widget refresh

    static func reloadWidgetTimelines() {
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }
}

// MARK: - Widget Puzzle Progress

/// Mutable state written by the interactive daily-puzzle widget as the user
/// taps to solve. Persisted in the App Group so the widget can survive
/// timeline refreshes and the app can observe completion.
struct WidgetPuzzleProgress: Codable, Equatable {
    let puzzleId: String
    var currentFEN: String
    /// Index into `playerMoves` (i.e. moves with the opponent's setup move
    /// dropped) for the NEXT move to be played. Even values expect a player
    /// move, odd values expect an opponent response.
    var solutionIndex: Int
    var selectedSquare: String?
    var lastMoveFrom: String?
    var lastMoveTo: String?
    var solved: Bool
    /// When set, the user has attempted a pawn-promotion move and the widget
    /// is waiting on a `PromoteIntent` to specify which piece to promote to.
    var pendingPromotionFrom: String? = nil
    var pendingPromotionTo: String? = nil
    /// Maps each occupied square to a stable numeric identity for its piece.
    /// Persisted so SwiftUI can animate `.position()` changes across intent
    /// updates in the widget (piece slides from `from` to `to` instead of
    /// disappearing/reappearing).
    var pieceIDBySquare: [String: Int] = [:]
    var nextPieceID: Int = 0
    /// Destination square of the most recent opponent response. Used by
    /// the widget view to apply a delayed `.animation()` to that piece so
    /// its move visually follows the user's move instead of coinciding.
    var opponentMoveTo: String? = nil
    /// Snapshot of the board **after the user's move but before the opponent
    /// response** was applied. When present, the timeline provider emits an
    /// extra entry rendering this state so the user's move can animate as
    /// its own render step — otherwise a captured piece would disappear
    /// with no animation because its ID is dropped by the opponent's
    /// capture in the same intent.
    var intermediateFEN: String? = nil
    var intermediatePieceIDBySquare: [String: Int]? = nil
    var intermediateLastMoveFrom: String? = nil
    var intermediateLastMoveTo: String? = nil
    /// Absolute time by which the intermediate entry has finished animating.
    /// Beyond this the provider stops emitting the two-entry sequence.
    var intermediateExpiresAt: Date? = nil
}

// MARK: - Daily Puzzle Snapshot

/// A minimal representation of the daily puzzle for widget rendering.
/// Kept small so it fits comfortably in App Group UserDefaults.
struct DailyPuzzleSnapshot: Codable, Equatable {
    let id: String
    let fen: String
    let rating: Int
    let playerIsWhite: Bool
    /// The date (start of day) this snapshot represents.
    let date: Date
    /// Full UCI move list including the opponent's setup move at index 0.
    /// Optional so older snapshots decoded from App Group storage still work.
    var moves: [String]?
    /// Raw Lichess theme tags (e.g. "mateIn2", "rookEndgame"). Optional so
    /// older snapshots decoded from App Group storage still work.
    var themes: [String]?
}
