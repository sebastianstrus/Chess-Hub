import AppIntents
import Foundation

extension Notification.Name {
    /// Posted when the user triggers the "Open Puzzle Rush" App Intent via
    /// Siri or the Shortcuts app. `AppState` observes this and presents
    /// Puzzle Rush over whatever is currently on screen.
    static let openPuzzleRushIntent = Notification.Name("com.sebastianstrus.chesshub.openPuzzleRushIntent")
}

// MARK: - App Intent

struct OpenPuzzleRushIntent: AppIntent {
    static var title: LocalizedStringResource = "Open Puzzle Rush"
    static var description = IntentDescription("Starts a Puzzle Rush time attack session.")

    /// Bring the app to the foreground when Siri or Shortcuts runs this intent.
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        NotificationCenter.default.post(name: .openPuzzleRushIntent, object: nil)
        return .result()
    }
}
