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

    static let deepLinkScheme = "chesshub"
    static let dailyPuzzleDeepLink = URL(string: "chesshub://daily-puzzle")!

    static var defaults: UserDefaults {
        UserDefaults(suiteName: appGroupID) ?? .standard
    }

    static func readDailyPuzzle() -> DailyPuzzleSnapshot? {
        guard let data = defaults.data(forKey: dailyPuzzleKey) else { return nil }
        return try? JSONDecoder().decode(DailyPuzzleSnapshot.self, from: data)
    }

    static func isSolved(_ id: String) -> Bool {
        let ids = defaults.stringArray(forKey: solvedIDsKey) ?? []
        return ids.contains(id)
    }
}

struct DailyPuzzleSnapshot: Codable, Equatable {
    let id: String
    let fen: String
    let rating: Int
    let playerIsWhite: Bool
    let date: Date
}
