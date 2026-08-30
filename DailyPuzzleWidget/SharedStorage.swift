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

    static func readBoardTheme() -> String? {
        defaults.string(forKey: boardThemeKey)
    }
}

struct DailyPuzzleSnapshot: Codable, Equatable {
    let id: String
    let fen: String
    let rating: Int
    let playerIsWhite: Bool
    let date: Date
}
