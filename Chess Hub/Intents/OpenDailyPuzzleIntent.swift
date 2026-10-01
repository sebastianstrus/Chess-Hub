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
    /// Source (English) phrases. Translations live in `AppShortcuts.xcstrings`
    /// so Siri recognizes the shortcut in every language the app supports.
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: OpenDailyPuzzleIntent(),
            phrases: [
                "Open Daily Puzzle in \(.applicationName)",
                "Daily Puzzle in \(.applicationName)",
                "\(.applicationName) Daily Puzzle"
            ],
            shortTitle: "Open Daily Puzzle",
            systemImageName: "puzzlepiece.fill"
        )
        AppShortcut(
            intent: OpenARPuzzleIntent(),
            phrases: [
                "Open Augmented Reality in \(.applicationName)",
                "Augmented Reality in \(.applicationName)",
                "\(.applicationName) Augmented Reality"
            ],
            shortTitle: "Open Augmented Reality",
            systemImageName: "arkit"
        )
        AppShortcut(
            intent: OpenPuzzleRushIntent(),
            phrases: [
                "Open Puzzle Rush in \(.applicationName)",
                "Puzzle Rush in \(.applicationName)",
                "\(.applicationName) Puzzle Rush"
            ],
            shortTitle: "Open Puzzle Rush",
            systemImageName: "bolt.fill"
        )
    }
}
