import Foundation
import UIKit
import UserNotifications

/// Forwards taps on the daily-puzzle notification through the standard
/// `openURL` pipeline so both the widget and the notification funnel into
/// the same `.onOpenURL` handler in the app.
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
        completionHandler([.banner, .sound, .badge])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        if let raw = userInfo[Self.deepLinkUserInfoKey] as? String,
           let url = URL(string: raw) {
            DispatchQueue.main.async {
                UIApplication.shared.open(url)
            }
        }
        completionHandler()
    }
}
