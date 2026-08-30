import AppIntents
import Foundation

extension Notification.Name {
    /// Posted when the user triggers the "Open Daily Puzzle" App Intent via
    /// Siri or the Shortcuts app. `AppState` observes this and presents the
    /// daily puzzle over whatever is currently on screen.
    static let openDailyPuzzleIntent = Notification.Name("com.sebastianstrus.chesshub.openDailyPuzzleIntent")
}

// MARK: - App Intent

struct OpenDailyPuzzleIntent: AppIntent {
    static var title: LocalizedStringResource = "Open Daily Puzzle"
    static var description = IntentDescription("Opens today's daily chess puzzle.")

    /// Bring the app to the foreground when Siri or Shortcuts runs this intent.
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        NotificationCenter.default.post(name: .openDailyPuzzleIntent, object: nil)
        return .result()
    }
}

// MARK: - App Shortcuts

struct ChessHubAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: OpenDailyPuzzleIntent(),
            phrases: [
                // English
                "\(.applicationName) Daily Puzzle",
                "\(.applicationName) puzzle",
                "Daily Puzzle in \(.applicationName)",
                "Open Daily Puzzle in \(.applicationName)",
                "Open today's puzzle in \(.applicationName)",
                "Show Daily Puzzle in \(.applicationName)",
                "Start Daily Puzzle in \(.applicationName)",
                // Polish
                "\(.applicationName) zagadka dnia",
                "Zagadka dnia w \(.applicationName)",
                "Otwórz zagadkę dnia w \(.applicationName)",
                "Pokaż zagadkę dnia w \(.applicationName)"
            ],
            shortTitle: "Open Daily Puzzle",
            systemImageName: "puzzlepiece.fill"
        )
    }
}
