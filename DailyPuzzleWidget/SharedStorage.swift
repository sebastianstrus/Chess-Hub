import SwiftUI
import Foundation
import WidgetKit

// MARK: - Shared Storage (App Group)
//
// Widget-side copy of the shared storage helpers. Kept in sync with the
// version in the main app under Chess Hub/Managers/SharedStorage.swift.

enum SharedStorage {
    static let appGroupID = "group.com.sebastianstrus.chesspuzzles"

    static let dailyPuzzleKey = "sharedDailyPuzzle"
    static let solvedIDsKey = "solvedPuzzleIDs"
    static let dailyPuzzleSolvedDateKey = "dailyPuzzleSolvedDate"
    static let boardThemeKey = "sharedBoardTheme"
    static let pieceSetKey = "sharedPieceSet"
    static let languageCodeKey = "sharedLanguageCode"
    static let widgetPuzzleProgressKey = "widgetPuzzleProgress"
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

    static func readDailyPuzzle() -> DailyPuzzleSnapshot? {
        guard let data = defaults.data(forKey: dailyPuzzleKey) else { return nil }
        return try? JSONDecoder().decode(DailyPuzzleSnapshot.self, from: data)
    }

    /// Whether today's daily puzzle has been solved today. Uses the shared
    /// solved-date value written by the main app rather than checking the
    /// global solved set, so puzzles that happened to be solved in another
    /// context don't appear pre-solved in the widget.
    static func isDailySolvedToday() -> Bool {
        guard let solved = defaults.object(forKey: dailyPuzzleSolvedDateKey) as? Date else {
            return false
        }
        return Calendar.current.isDate(solved, inSameDayAs: Date())
    }

    static func writeDailySolvedDate(_ date: Date?) {
        if let date {
            defaults.set(date, forKey: dailyPuzzleSolvedDateKey)
        } else {
            defaults.removeObject(forKey: dailyPuzzleSolvedDateKey)
        }
    }

    // MARK: Daily puzzle reset signal

    /// Written when the user taps the again-button to reset today's daily
    /// puzzle. The app reads this on foreground to revert its own local
    /// solved state (which a plain date comparison can't do, since a reset
    /// must move state backward to unsolved).
    static func writeDailyPuzzleResetAt(_ date: Date) {
        defaults.set(date, forKey: dailyPuzzleResetAtKey)
    }

    static func readBoardTheme() -> String? {
        defaults.string(forKey: boardThemeKey)
    }

    static func readPieceSet() -> String? {
        defaults.string(forKey: pieceSetKey)
    }

    // MARK: Language

    static func readLanguageCode() -> String? {
        defaults.string(forKey: languageCodeKey)
    }

    /// The `.lproj` bundle matching the app's selected interface language
    /// (see `LanguageManager` in the main app). The widget extension is a
    /// separate process whose `String(localized:)`/`Text(_:)` calls resolve
    /// their locale once per process from the system locale, so matching
    /// the in-app picker requires passing this bundle explicitly — same
    /// reasoning as the main app's `L(_:)` helper.
    static var localizationBundle: Bundle {
        guard let code = readLanguageCode(),
              let path = Bundle.main.path(forResource: code, ofType: "lproj") else {
            return .main
        }
        return Bundle(path: path) ?? .main
    }

    /// Locale matching the selected language, used so plural-category
    /// selection (e.g. Polish "few" vs. "many") follows the in-app language
    /// override instead of the system's locale when they differ.
    static var localizationLocale: Locale {
        guard let code = readLanguageCode() else { return .current }
        return Locale(identifier: code)
    }

    /// Right-to-left for Arabic, Hebrew and Urdu so the widget mirrors the
    /// app's selected language rather than the system's.
    static var localizationLayoutDirection: LayoutDirection {
        let code = readLanguageCode() ?? Bundle.main.preferredLocalizations.first ?? "en"
        return Locale.Language(identifier: code).characterDirection == .rightToLeft ? .rightToLeft : .leftToRight
    }

    // MARK: Interactive puzzle progress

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
    /// used to solve a puzzle. Incremented by the widget on each new solve,
    /// read by the app for display in statistics.
    static func incrementWidgetSolvedCount() {
        let current = defaults.integer(forKey: widgetSolvedCountKey)
        defaults.set(current + 1, forKey: widgetSolvedCountKey)
    }
}

/// Looks up a localized string using the app's selected interface language.
/// Mirrors the main app's `L(_:)` helper — see `SharedStorage.localizationBundle`
/// for why the widget can't just rely on `String(localized:)`'s default bundle.
func WL(_ key: String.LocalizationValue) -> String {
    String(localized: key, bundle: SharedStorage.localizationBundle, locale: SharedStorage.localizationLocale)
}

struct DailyPuzzleSnapshot: Codable, Equatable {
    let id: String
    let fen: String
    let rating: Int
    let playerIsWhite: Bool
    let date: Date
    /// Full UCI move list including the opponent's setup move at index 0.
    /// Optional so older snapshots decoded from App Group storage still work.
    var moves: [String]?
    /// Raw Lichess theme tags (e.g. "mateIn2", "rookEndgame"). Optional so
    /// older snapshots decoded from App Group storage still work.
    var themes: [String]?
}

/// Mutable state written by the interactive daily-puzzle widget as the user
/// taps to solve. Persisted in the App Group so the widget can survive
/// timeline refreshes and the app can observe completion.
struct WidgetPuzzleProgress: Codable, Equatable {
    let puzzleId: String
    var currentFEN: String
    /// Index into `playerMoves` (moves with the opponent's setup move dropped)
    /// for the NEXT move to be played. Even values expect a player move,
    /// odd values expect an opponent response (auto-applied by the intent).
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
