import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var appState: AppState
    @State private var showPermissionDeniedAlert = false
    @State private var showIntro = false
    
    var body: some View {
        NavigationView {
            ZStack {
                DS.Colors.background.ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 20) {
                        // Daily Reminder Section
                        SettingsSection(title: String(localized: "settings.dailyReminder")) {
                            VStack(spacing: 12) {
                                Toggle(isOn: Binding(
                                    get: { appState.dailyReminderEnabled },
                                    set: { newValue in
                                        appState.toggleDailyReminder(newValue) { denied in
                                            if denied {
                                                showPermissionDeniedAlert = true
                                            }
                                        }
                                    }
                                )) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(String(localized: "settings.dailyReminder"))
                                            .font(.body)
                                            .foregroundColor(DS.Colors.textPrimary)
                                        Text(String(localized: "settings.dailyReminder.description"))
                                            .font(.caption)
                                            .foregroundColor(DS.Colors.textSecondary)
                                    }
                                }
                                .tint(DS.Colors.gold)
                                
                                // Time Picker - shown when reminder is enabled
                                if appState.dailyReminderEnabled {
                                    Divider()
                                        .background(DS.Colors.border)
                                    
                                    HStack {
                                        Text(String(localized: "settings.reminderTime"))
                                            .font(.body)
                                            .foregroundColor(DS.Colors.textPrimary)
                                        
                                        Spacer()
                                        
                                        DatePicker(
                                            "",
                                            selection: Binding(
                                                get: { appState.dailyReminderTime },
                                                set: { appState.updateReminderTime($0) }
                                            ),
                                            displayedComponents: .hourAndMinute
                                        )
                                        .labelsHidden()
                                        .tint(DS.Colors.gold)
                                    }
                                }
                            }
                        }
                        
                        // Sound Settings Section
                        SettingsSection(title: String(localized: "settings.sound")) {
                            Toggle(isOn: $appState.soundEnabled) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(String(localized: "settings.sound"))
                                        .font(.body)
                                        .foregroundColor(DS.Colors.textPrimary)
                                    Text(String(localized: "settings.sound.description"))
                                        .font(.caption)
                                        .foregroundColor(DS.Colors.textSecondary)
                                }
                            }
                            .tint(DS.Colors.gold)
                        }
                        
                        // Language Section
                        SettingsSection(title: String(localized: "settings.language")) {
                            Button(action: openLanguageSettings) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(String(localized: "settings.language"))
                                            .font(.body)
                                            .foregroundColor(DS.Colors.textPrimary)
                                            .multilineTextAlignment(.leading)
                                        Text(String(localized: "settings.language.description"))
                                            .font(.caption)
                                            .foregroundColor(DS.Colors.textSecondary)
                                            .multilineTextAlignment(.leading)
                                    }
                                    Spacer()
                                    Text(currentLanguageName)
                                        .font(.body)
                                        .foregroundColor(DS.Colors.textTertiary)
                                    Image(systemName: "chevron.right")
                                        .font(.caption)
                                        .foregroundColor(DS.Colors.textTertiary)
                                }
                            }
                        }
                        
                        // Introduction Section
                        SettingsSection(title: String(localized: "settings.intro")) {
                            Button(action: { showIntro = true }) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(String(localized: "settings.intro"))
                                            .font(.body)
                                            .foregroundColor(DS.Colors.textPrimary)
                                            .multilineTextAlignment(.leading)
                                        Text(String(localized: "settings.intro.description"))
                                            .font(.caption)
                                            .foregroundColor(DS.Colors.textSecondary)
                                            .multilineTextAlignment(.leading)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption)
                                        .foregroundColor(DS.Colors.textTertiary)
                                }
                            }
                        }

                        // About Section
                        SettingsSection(title: String(localized: "settings.about")) {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(String(localized: "settings.version"))
                                        .font(.body)
                                        .foregroundColor(DS.Colors.textPrimary)
                                    Text(appVersion)
                                        .font(.caption)
                                        .foregroundColor(DS.Colors.textSecondary)
                                }
                                Spacer()
                            }
                        }
                        
                        Spacer()
                    }
                    .padding(.top, 20)
                    .padding(.horizontal, 20)
                }
            }
            .navigationTitle(String(localized: "tab.settings"))
            .navigationBarTitleDisplayMode(.large)
            .alert(String(localized: "settings.permissionDenied.title"), isPresented: $showPermissionDeniedAlert) {
                Button(String(localized: "settings.openSettings"), role: .none) {
                    openAppSettings()
                }
                Button(String(localized: "settings.cancel"), role: .cancel) { }
            } message: {
                Text(String(localized: "settings.permissionDenied.message"))
            }
            .sheet(isPresented: $showIntro) {
                OnboardingView()
                    .environmentObject(appState)
            }
        }
    }
    
    // Get the current language name
    private var currentLanguageName: String {
        let locale = Locale.current
        let languageCode = locale.language.languageCode?.identifier ?? "en"
        
        // Map language codes to display names
        let languageNames: [String: String] = [
            "en": "English",
            "de": "Deutsch",
            "es": "Español",
            "fr": "Français",
            "it": "Italiano",
            "ja": "日本語",
            "nb": "Norsk Bokmål",
            "pl": "Polski",
            "pt": "Português (Brasil)",
            "sv": "Svenska",
            "uk": "Українська"
        ]
        
        return languageNames[languageCode] ?? "English"
    }
    
    // Get app version and build number
    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
    
    // Open language settings in iOS Settings app
    private func openLanguageSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
    
    // Open app settings
    private func openAppSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
}

// Settings Section Component
struct SettingsSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 0) {
                content
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
            }
            .background(DS.Colors.surface)
            .cornerRadius(12)
        }
    }
}

#Preview {
    SettingsView()
        .environmentObject(AppState())
}
