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
    func requestPermissionAndSchedule(at time: Date = Date(), completion: ((Bool) -> Void)? = nil) {
        // First check if we already have permission
        checkAuthorizationStatus { [weak self] alreadyAuthorized in
            if alreadyAuthorized {
                // Already authorized - just schedule
                self?.scheduleDailyReminder(at: time)
                completion?(true)
            } else {
                // Request authorization first
                self?.requestAuthorization { granted in
                    if granted {
                        self?.scheduleDailyReminder(at: time)
                    }
                    completion?(granted)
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
        UNUserNotificationCenter.current().setBadgeCount(0)
    }
}
