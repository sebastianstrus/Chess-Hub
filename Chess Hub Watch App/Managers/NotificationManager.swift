import Foundation
import UserNotifications

class NotificationManager {
    static let shared = NotificationManager()
    
    private init() {}
    
    // Request notification permission
    func requestAuthorization(completion: @escaping (Bool) -> Void) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            DispatchQueue.main.async {
                completion(granted)
            }
        }
    }
    
    // Check current authorization status
    func checkAuthorizationStatus(completion: @escaping (Bool) -> Void) {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async {
                completion(settings.authorizationStatus == .authorized)
            }
        }
    }
    
    // Request permission and schedule daily reminder
    // Completion returns: (granted: Bool, wasPreviouslyDenied: Bool)
    func requestPermissionAndSchedule(at time: Date = Date(), completion: ((Bool, Bool) -> Void)? = nil) {
        // Check current authorization status
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            DispatchQueue.main.async {
                switch settings.authorizationStatus {
                case .authorized:
                    // Already authorized - just schedule
                    self?.scheduleDailyReminder(at: time)
                    completion?(true, false)
                    
                case .denied:
                    // Previously denied - inform user to go to settings
                    completion?(false, true)
                    
                case .notDetermined:
                    // First time - request permission
                    self?.requestAuthorization { granted in
                        if granted {
                            self?.scheduleDailyReminder(at: time)
                            completion?(true, false)
                        } else {
                            // User just denied for first time
                            completion?(false, false)
                        }
                    }
                    
                case .provisional, .ephemeral:
                    // Treat as not determined
                    self?.requestAuthorization { granted in
                        if granted {
                            self?.scheduleDailyReminder(at: time)
                            completion?(true, false)
                        } else {
                            completion?(false, false)
                        }
                    }
                    
                @unknown default:
                    completion?(false, false)
                }
            }
        }
    }
    
    // Schedule daily reminder for the puzzle at a specific time
    private func scheduleDailyReminder(at time: Date = Date()) {
        // Cancel any existing reminders first
        cancelDailyReminder()
        
        // Create notification content
        let content = UNMutableNotificationContent()
        content.title = String(localized: "notification.dailyPuzzle.title")
        content.body = String(localized: "notification.dailyPuzzle.body")
        content.sound = .default
        content.badge = 1
        // Deep link so tapping the notification opens the daily puzzle,
        // the same as tapping the widget.
        content.userInfo = [
            "deepLink": SharedStorage.dailyPuzzleDeepLink.absoluteString
        ]
        
        // Extract hour and minute from the provided time
        let calendar = Calendar.current
        let components = calendar.dateComponents([.hour, .minute], from: time)
        
        var dateComponents = DateComponents()
        dateComponents.hour = components.hour ?? 9
        dateComponents.minute = components.minute ?? 0
        
        let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
        
        // Create the request
        let request = UNNotificationRequest(
            identifier: "dailyPuzzleReminder",
            content: content,
            trigger: trigger
        )
        
        // Schedule the notification
        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                print("Error scheduling daily reminder: \(error.localizedDescription)")
            }
        }
    }
    
    // Cancel daily reminder
    func cancelDailyReminder() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["dailyPuzzleReminder"])
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: ["dailyPuzzleReminder"])
    }
    
    // Reset badge count
    func resetBadgeCount() {
        #if os(iOS)
        UNUserNotificationCenter.current().setBadgeCount(0)
        #endif
    }
}
