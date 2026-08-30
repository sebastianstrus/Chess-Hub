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

    // MARK: Board theme

    static func writeBoardTheme(_ rawValue: String) {
        defaults.set(rawValue, forKey: boardThemeKey)
    }

    static func readBoardTheme() -> String? {
        defaults.string(forKey: boardThemeKey)
    }

    // MARK: Widget refresh

    static func reloadWidgetTimelines() {
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }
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
}
