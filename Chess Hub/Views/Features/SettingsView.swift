import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var appState: AppState
    @Environment(SubscriptionManager.self) private var subs
    @State private var showPermissionDeniedAlert = false
    @State private var showIntro = false
    @State private var showPaywall = false
    @State private var showRestoreNoneAlert = false

    var body: some View {
        NavigationStack {
            ZStack {
                DS.Colors.background.ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 20) {
                        // Premium Section
                        premiumSection

                        // Statistics Section
                        SettingsSection(title: String(localized: "settings.statistics")) {
                            NavigationLink(destination: StatisticsView()) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(String(localized: "settings.statistics"))
                                            .font(.body)
                                            .foregroundColor(DS.Colors.textPrimary)
                                            .multilineTextAlignment(.leading)
                                        Text(String(localized: "settings.statistics.description"))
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
                            VStack(spacing: 12) {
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
                                
                                if appState.soundEnabled {
                                    Divider()
                                        .background(DS.Colors.border)
                                    
                                    Toggle(isOn: $appState.failureSoundEnabled) {
                                        Text(String(localized: "settings.sound.failure"))
                                            .font(.body)
                                            .foregroundColor(DS.Colors.textPrimary)
                                    }
                                    .tint(DS.Colors.gold)
                                    
                                    Toggle(isOn: $appState.successSoundEnabled) {
                                        Text(String(localized: "settings.sound.success"))
                                            .font(.body)
                                            .foregroundColor(DS.Colors.textPrimary)
                                    }
                                    .tint(DS.Colors.gold)
                                }
                            }
                        }
                        
                        // Auto-advance Section
                        SettingsSection(title: String(localized: "settings.autoAdvance")) {
                            Toggle(isOn: $appState.autoAdvanceEnabled) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(String(localized: "settings.autoAdvance"))
                                        .font(.body)
                                        .foregroundColor(DS.Colors.textPrimary)
                                    Text(String(localized: "settings.autoAdvance.description"))
                                        .font(.caption)
                                        .foregroundColor(DS.Colors.textSecondary)
                                }
                            }
                            .tint(DS.Colors.gold)
                        }

                        // Board Theme Section
                        SettingsSection(title: String(localized: "settings.boardTheme")) {
                            VStack(alignment: .leading, spacing: 12) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(String(localized: "settings.boardTheme"))
                                        .font(.body)
                                        .foregroundColor(DS.Colors.textPrimary)
                                    Text(String(localized: "settings.boardTheme.description"))
                                        .font(.caption)
                                        .foregroundColor(DS.Colors.textSecondary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)

                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 12) {
                                        ForEach(DS.BoardTheme.allCases) { theme in
                                            BoardThemeOption(
                                                theme: theme,
                                                isSelected: appState.boardTheme == theme
                                            ) {
                                                appState.boardTheme = theme
                                            }
                                        }
                                    }
                                    .padding(.vertical, 4)
                                }
                            }
                        }

                        // Piece Set Section
                        SettingsSection(title: String(localized: "settings.pieceSet")) {
                            VStack(alignment: .leading, spacing: 12) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(String(localized: "settings.pieceSet"))
                                        .font(.body)
                                        .foregroundColor(DS.Colors.textPrimary)
                                    Text(String(localized: "settings.pieceSet.description"))
                                        .font(.caption)
                                        .foregroundColor(DS.Colors.textSecondary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)

                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 12) {
                                        ForEach(DS.PieceSet.allCases) { set in
                                            PieceSetOption(
                                                pieceSet: set,
                                                boardTheme: appState.boardTheme,
                                                isSelected: appState.pieceSet == set
                                            ) {
                                                appState.pieceSet = set
                                            }
                                        }
                                    }
                                    .padding(.vertical, 4)
                                }
                            }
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

                        // Rate App Section
                        SettingsSection(title: String(localized: "settings.rateApp")) {
                            Button(action: { ReviewManager.openWriteReviewPage() }) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(String(localized: "settings.rateApp"))
                                            .font(.body)
                                            .foregroundColor(DS.Colors.textPrimary)
                                            .multilineTextAlignment(.leading)
                                        Text(String(localized: "settings.rateApp.description"))
                                            .font(.caption)
                                            .foregroundColor(DS.Colors.textSecondary)
                                            .multilineTextAlignment(.leading)
                                    }
                                    Spacer()
                                    Image(systemName: "star.fill")
                                        .font(.system(size: 14))
                                        .foregroundColor(DS.Colors.gold)
                                    Image(systemName: "chevron.right")
                                        .font(.caption)
                                        .foregroundColor(DS.Colors.textTertiary)
                                }
                            }
                        }
                        
                        // Attributions Section
                        SettingsSection(title: String(localized: "settings.attributions")) {
                            NavigationLink(destination: AttributionsView()) {
                                HStack {
                                    Text(String(localized: "settings.attributions"))
                                        .font(.body)
                                        .foregroundColor(DS.Colors.textPrimary)
                                        .multilineTextAlignment(.leading)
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
            .fullScreenCover(isPresented: $showPaywall) {
                PaywallView()
                    .environment(subs)
            }
            .alert(String(localized: "Nothing to Restore"), isPresented: $showRestoreNoneAlert) {
                Button(String(localized: "OK"), role: .cancel) { }
            } message: {
                Text(String(localized: "No active premium purchases were found on your Apple ID."))
            }
        }
    }

    // Premium section (upgrade or active status)
    @ViewBuilder
    private var premiumSection: some View {
        if subs.isPremium {
            SettingsSection(title: String(localized: "Chess Hub Premium")) {
                HStack(spacing: DS.Spacing.md) {
                    ZStack {
                        Circle().fill(DS.Colors.gold.opacity(0.15)).frame(width: 40, height: 40)
                            .overlay(Circle().strokeBorder(DS.Colors.gold.opacity(0.4), lineWidth: 1))
                        Image(systemName: "crown.fill")
                            .font(.system(size: 16))
                            .foregroundColor(DS.Colors.gold)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(String(localized: "Premium Active"))
                            .font(.body).foregroundColor(DS.Colors.textPrimary)
                        Text(String(localized: "You have unlimited access."))
                            .font(.caption).foregroundColor(DS.Colors.textSecondary)
                    }
                    Spacer()
                }
            }
        } else {
            Button {
                showPaywall = true
            } label: {
                HStack(spacing: DS.Spacing.md) {
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [DS.Colors.goldLight, DS.Colors.gold],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 44, height: 44)
                        Image(systemName: "crown.fill")
                            .font(.system(size: 18))
                            .foregroundColor(DS.Colors.background)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(String(localized: "Upgrade to Premium"))
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(DS.Colors.textPrimary)
                        Text(String(localized: "Unlock all categories and features"))
                            .font(.caption)
                            .foregroundColor(DS.Colors.textSecondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundColor(DS.Colors.textTertiary)
                }
                .padding(DS.Spacing.md)
                .background(DS.Colors.surface)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(DS.Colors.gold.opacity(0.35), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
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

// Piece Set Picker Option
// Renders a mini board tile with the set's white king + black king so the
// user can preview each set's artwork before applying it.
struct PieceSetOption: View {
    let pieceSet: DS.PieceSet
    let boardTheme: DS.BoardTheme
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            VStack(spacing: 6) {
                ZStack {
                    // Two-square tile so users can see the pieces on both
                    // light and dark backgrounds.
                    HStack(spacing: 0) {
                        Rectangle().fill(boardTheme.lightSquare)
                        Rectangle().fill(boardTheme.darkSquare)
                    }
                    HStack(spacing: 0) {
                        Image(pieceSet.assetName(colorChar: "w", typeChar: "K"))
                            .resizable()
                            .scaledToFit()
                            .padding(2)
                        Image(pieceSet.assetName(colorChar: "b", typeChar: "K"))
                            .resizable()
                            .scaledToFit()
                            .padding(2)
                    }
                }
                .frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(isSelected ? DS.Colors.gold : DS.Colors.border, lineWidth: isSelected ? 2 : 1)
                )

                Text(pieceSet.displayName)
                    .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                    .foregroundColor(isSelected ? DS.Colors.gold : DS.Colors.textSecondary)
            }
        }
        .buttonStyle(.plain)
    }
}

// Board Theme Picker Option
struct BoardThemeOption: View {
    let theme: DS.BoardTheme
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            VStack(spacing: 6) {
                VStack(spacing: 0) {
                    HStack(spacing: 0) {
                        Rectangle().fill(theme.lightSquare)
                        Rectangle().fill(theme.darkSquare)
                    }
                    HStack(spacing: 0) {
                        Rectangle().fill(theme.darkSquare)
                        Rectangle().fill(theme.lightSquare)
                    }
                }
                .frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(isSelected ? DS.Colors.gold : DS.Colors.border, lineWidth: isSelected ? 2 : 1)
                )

                Text(theme.displayName)
                    .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                    .foregroundColor(isSelected ? DS.Colors.gold : DS.Colors.textSecondary)
            }
        }
        .buttonStyle(.plain)
    }
}

// Attributions List
struct AttributionsView: View {
    private struct AttributionItem: Identifiable {
        let id = UUID()
        let name: String
        let credit: String
        let license: String
    }

    private let chessAssets: [AttributionItem] = [
        AttributionItem(
            name: "cburnett Set",
            credit: "Created by Colin M.L. Burnett.",
            license: "Licensed under CC BY-SA 3.0 / GPL."
        ),
        AttributionItem(
            name: "Merida Set",
            credit: "Created by Armando H. Marroquin.",
            license: "Licensed under GNU General Public License v2+ (GPLv2+)."
        ),
        AttributionItem(
            name: "Kosal Set",
            credit: "Created by Kosal Sen / Philatype.",
            license: "Licensed under CC BY 4.0."
        ),
        AttributionItem(
            name: "Kaneo Set",
            credit: "Created by Kadagaden.",
            license: "Open Source / Permissive License."
        ),
        AttributionItem(
            name: "Chessnut Set",
            credit: "Created by Alexis Luengas.",
            license: "Licensed under Apache License 2.0."
        ),
        AttributionItem(
            name: "Celtic & Fantasy Sets",
            credit: "Created by Maurizio Monge.",
            license: "Licensed under MIT License / LGPL."
        ),
        AttributionItem(
            name: "RhosGFX Set",
            credit: "Created by RhosGFX.",
            license: "Dedicated to the Public Domain (CC0 1.0)."
        ),
        AttributionItem(
            name: "Chess Puzzles Data",
            credit: "Sourced from Lichess.org. Puzzles are generated from games played by the Lichess community.",
            license: "Licensed under CC0 1.0 Universal (Public Domain)."
        ),
        AttributionItem(
            name: "3D Chess Set",
            credit: "Created by Riley Queen via Poly Haven.",
            license: "Dedicated to the Public Domain (CC0 1.0)."
        )
    ]
    
    var body: some View {
        ZStack {
            DS.Colors.background.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 20) {
                    SettingsSection(title: String(localized: "settings.attributions.chessAssets")) {
                        VStack(spacing: 12) {
                            ForEach(Array(chessAssets.enumerated()), id: \.element.id) { index, item in
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.name)
                                        .font(.body)
                                        .foregroundColor(DS.Colors.textPrimary)
                                        .multilineTextAlignment(.leading)
                                    Text(item.credit)
                                        .font(.caption)
                                        .foregroundColor(DS.Colors.textSecondary)
                                        .multilineTextAlignment(.leading)
                                    Text(item.license)
                                        .font(.caption)
                                        .foregroundColor(DS.Colors.textSecondary)
                                        .multilineTextAlignment(.leading)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)

                                if index < chessAssets.count - 1 {
                                    Divider()
                                        .background(DS.Colors.border)
                                }
                            }
                        }
                    }

                    Spacer()
                }
                .padding(.top, 20)
                .padding(.horizontal, 20)
            }
        }
        .navigationTitle(String(localized: "settings.attributions"))
        .navigationBarTitleDisplayMode(.large)
    }
}

#Preview {
    SettingsView()
        .environmentObject(AppState())
        .environment(SubscriptionManager())
}
