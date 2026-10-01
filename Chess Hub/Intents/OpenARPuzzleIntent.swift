import AppIntents
import Foundation

extension Notification.Name {
    /// Posted when the user triggers the "Open Augmented Reality" App Intent
    /// via Siri or the Shortcuts app. `AppState` observes this and presents
    /// an AR puzzle over whatever is currently on screen.
    static let openARPuzzleIntent = Notification.Name("com.sebastianstrus.chesshub.openARPuzzleIntent")
}

// MARK: - App Intent

struct OpenARPuzzleIntent: AppIntent {
    static var title: LocalizedStringResource = "Open Augmented Reality"
    static var description = IntentDescription("Opens a chess puzzle in Augmented Reality.")

    /// Bring the app to the foreground when Siri or Shortcuts runs this intent.
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        NotificationCenter.default.post(name: .openARPuzzleIntent, object: nil)
        return .result()
    }
}
