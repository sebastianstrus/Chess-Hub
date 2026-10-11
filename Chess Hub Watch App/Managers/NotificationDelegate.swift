import Foundation
import UserNotifications

/// Forwards taps on the daily-puzzle notification to `AppState` so the
/// daily puzzle solver is presented, mirroring the iPhone app's behavior.
final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationDelegate()

    static let deepLinkUserInfoKey = "deepLink"

    // Show the banner even while the app is in the foreground so users
    // can still tap it to open the daily puzzle.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        if userInfo[Self.deepLinkUserInfoKey] as? String == SharedStorage.dailyPuzzleDeepLink.absoluteString {
            DispatchQueue.main.async {
                NotificationCenter.default.post(name: .openDailyPuzzleIntent, object: nil)
            }
        }
        completionHandler()
    }
}
