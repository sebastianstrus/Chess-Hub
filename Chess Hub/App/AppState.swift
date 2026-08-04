import SwiftUI
import Combine

// MARK: - App State

class AppState: ObservableObject {
    @Published var hasSeenOnboarding: Bool {
        didSet { UserDefaults.standard.set(hasSeenOnboarding, forKey: "hasSeenOnboarding") }
    }
    @Published var showSplash: Bool = true
    
    @Published var soundEnabled: Bool {
        didSet {
            UserDefaults.standard.set(soundEnabled, forKey: "soundEnabled")
            SoundManager.shared.soundEnabled = soundEnabled
        }
    }
    
    @Published var dailyReminderEnabled: Bool = false
    
    @Published var dailyReminderTime: Date = Date()
    
    // Toggle daily reminder with permission handling
    // Completion parameter: shouldShowAlert (true = show "go to settings" alert)
    func toggleDailyReminder(_ enabled: Bool, completion: ((Bool) -> Void)? = nil) {
        if enabled {
            // Request permission first, then enable
            NotificationManager.shared.requestPermissionAndSchedule(at: dailyReminderTime) { [weak self] granted, wasPreviouslyDenied in
                DispatchQueue.main.async {
                    if granted {
                        self?.dailyReminderEnabled = true
                        UserDefaults.standard.set(true, forKey: "dailyReminderEnabled")
                        completion?(false) // Don't show alert
                    } else {
                        self?.dailyReminderEnabled = false
                        UserDefaults.standard.set(false, forKey: "dailyReminderEnabled")
                        // Only show alert if permission was previously denied
                        completion?(wasPreviouslyDenied)
                    }
                }
            }
        } else {
            dailyReminderEnabled = false
            UserDefaults.standard.set(false, forKey: "dailyReminderEnabled")
            NotificationManager.shared.cancelDailyReminder()
            completion?(false) // Don't show alert
        }
    }
    
    // Update reminder time
    func updateReminderTime(_ time: Date) {
        dailyReminderTime = time
        if let encoded = try? JSONEncoder().encode(time) {
            UserDefaults.standard.set(encoded, forKey: "dailyReminderTime")
        }
        // Reschedule with new time if reminder is enabled
        if dailyReminderEnabled {
            NotificationManager.shared.requestPermissionAndSchedule(at: time) { _, _ in }
        }
    }

    init() {
        self.hasSeenOnboarding = UserDefaults.standard.bool(forKey: "hasSeenOnboarding")
        
        // Sound is enabled by default
        if UserDefaults.standard.object(forKey: "soundEnabled") == nil {
            self.soundEnabled = true
            UserDefaults.standard.set(true, forKey: "soundEnabled")
        } else {
            self.soundEnabled = UserDefaults.standard.bool(forKey: "soundEnabled")
        }
        
        // Daily reminder time - default to 9:00 AM
        if let data = UserDefaults.standard.data(forKey: "dailyReminderTime"),
           let decoded = try? JSONDecoder().decode(Date.self, from: data) {
            self.dailyReminderTime = decoded
        } else {
            // Create default time: 9:00 AM
            var components = DateComponents()
            components.hour = 9
            components.minute = 0
            self.dailyReminderTime = Calendar.current.date(from: components) ?? Date()
        }
        
        // Daily reminder is disabled by default (user must opt-in)
        self.dailyReminderEnabled = UserDefaults.standard.bool(forKey: "dailyReminderEnabled")
        
        // Sync with SoundManager
        SoundManager.shared.soundEnabled = soundEnabled
        
        // Request permission and schedule reminder if enabled
        if dailyReminderEnabled {
            NotificationManager.shared.requestPermissionAndSchedule(at: dailyReminderTime) { _, _ in }
        }
    }
}

// MARK: - Root View

struct RootView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        ZStack {
            if appState.showSplash {
                SplashView()
                    .transition(.opacity)
                    .zIndex(2)
            } else if !appState.hasSeenOnboarding {
                OnboardingView()
                    .transition(.asymmetric(
                        insertion: .opacity,
                        removal: .move(edge: .leading).combined(with: .opacity)
                    ))
                    .zIndex(1)
            } else {
                MainTabView()
                    .transition(.opacity)
                    .zIndex(0)
            }
        }
        .animation(.easeInOut(duration: 0.6), value: appState.showSplash)
        .animation(.easeInOut(duration: 0.5), value: appState.hasSeenOnboarding)
    }
}
