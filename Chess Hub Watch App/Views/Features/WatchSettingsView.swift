import SwiftUI

struct WatchSettingsView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(PuzzleStore.self) private var store
    @Environment(SubscriptionManager.self) private var subs

    var body: some View {
        List {
            Section {
                HStack(spacing: 8) {
                    Image(systemName: subs.isPremium ? "crown.fill" : "lock.fill")
                        .foregroundStyle(DS.Colors.gold)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(subs.isPremium ? String(localized: "premium.status.active") : String(localized: "premium.status.free"))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(DS.Colors.textPrimary)
                        Text(subs.isPremium ? String(localized: "premium.status.activeSubtitle") : String(localized: "premium.status.freeSubtitle"))
                            .font(.system(size: 10))
                            .foregroundStyle(DS.Colors.textTertiary)
                    }
                }
            }

            Section {
                Picker(selection: $appState.boardTheme) {
                    ForEach(DS.BoardTheme.allCases) { theme in
                        Text(theme.displayName).tag(theme)
                    }
                } label: {
                    Text(String(localized: "settings.boardTheme"))
                }

                Picker(selection: $appState.pieceSet) {
                    ForEach(DS.PieceSet.allCases) { set in
                        Text(set.displayName).tag(set)
                    }
                } label: {
                    Text(String(localized: "settings.pieceSet"))
                }
            }

            Section {
                Toggle(String(localized: "settings.sound"), isOn: $appState.soundEnabled)
                if appState.soundEnabled {
                    Toggle(String(localized: "settings.sound.success"), isOn: $appState.successSoundEnabled)
                    Toggle(String(localized: "settings.sound.failure"), isOn: $appState.failureSoundEnabled)
                }
                Toggle(String(localized: "settings.autoAdvance"), isOn: $appState.autoAdvanceEnabled)
            }

            Section {
                NavigationLink {
                    WatchStatisticsView()
                } label: {
                    Label(String(localized: "settings.statistics"), systemImage: "chart.bar.fill")
                }
            }

            Section {
                NavigationLink {
                    WatchLanguagePickerView()
                } label: {
                    HStack {
                        Image(systemName: "globe")
                            .foregroundStyle(DS.Colors.gold)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(String(localized: "settings.language"))
                                .font(.system(size: 13, weight: .medium))
                            Text(WatchLanguageOverride.currentDisplayName)
                                .font(.system(size: 11))
                                .foregroundStyle(DS.Colors.textTertiary)
                        }
                    }
                }
            }
        }
        .navigationTitle("Settings")
    }
}

// MARK: - Supported Languages

struct WatchSupportedLanguage: Identifiable, Hashable {
    let code: String
    let displayName: String
    var id: String { code }
}

enum WatchLanguageOverride {
    static let selectionKey = "selectedAppLanguage"
    static let appleLanguagesKey = "AppleLanguages"

    static let supported: [WatchSupportedLanguage] = [
        .init(code: "en", displayName: "English"),
        .init(code: "de", displayName: "Deutsch"),
        .init(code: "es", displayName: "Español"),
        .init(code: "fr", displayName: "Français"),
        .init(code: "it", displayName: "Italiano"),
        .init(code: "ja", displayName: "日本語"),
        .init(code: "nb", displayName: "Norsk Bokmål"),
        .init(code: "pl", displayName: "Polski"),
        .init(code: "pt-BR", displayName: "Português (Brasil)"),
        .init(code: "sv", displayName: "Svenska"),
        .init(code: "uk", displayName: "Українська")
    ]

    static var selectedCode: String? {
        UserDefaults.standard.string(forKey: selectionKey)
    }

    static func setSelected(_ code: String) {
        UserDefaults.standard.set(code, forKey: selectionKey)
        UserDefaults.standard.set([code], forKey: appleLanguagesKey)
    }

    static func clearSelection() {
        UserDefaults.standard.removeObject(forKey: selectionKey)
        UserDefaults.standard.removeObject(forKey: appleLanguagesKey)
    }

    /// Human-readable name of the language currently used by the app UI. Uses
    /// the user's override if set, otherwise the effective bundle
    /// localization.
    static var currentDisplayName: String {
        let code = selectedCode ?? Bundle.main.preferredLocalizations.first ?? "en"
        if let match = supported.first(where: { $0.code == code }) {
            return match.displayName
        }
        // Match by base language (e.g. "pt" -> "pt-BR")
        let base = String(code.prefix(2))
        if let match = supported.first(where: { $0.code.hasPrefix(base) }) {
            return match.displayName
        }
        return "English"
    }
}

// MARK: - Language Picker

struct WatchLanguagePickerView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var selectedCode: String? = WatchLanguageOverride.selectedCode
    @State private var showRestartAlert = false

    var body: some View {
        List {
            Section {
                Button {
                    WatchLanguageOverride.clearSelection()
                    selectedCode = nil
                    showRestartAlert = true
                } label: {
                    HStack {
                        Text(String(localized: "settings.language.system"))
                            .foregroundStyle(DS.Colors.textPrimary)
                        Spacer()
                        if selectedCode == nil {
                            Image(systemName: "checkmark")
                                .foregroundStyle(DS.Colors.gold)
                        }
                    }
                }
                .buttonStyle(.plain)
            }

            Section {
                ForEach(WatchLanguageOverride.supported) { lang in
                    Button {
                        WatchLanguageOverride.setSelected(lang.code)
                        selectedCode = lang.code
                        showRestartAlert = true
                    } label: {
                        HStack {
                            Text(lang.displayName)
                                .foregroundStyle(DS.Colors.textPrimary)
                            Spacer()
                            if selectedCode == lang.code {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(DS.Colors.gold)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .navigationTitle(String(localized: "settings.language"))
        .alert(
            String(localized: "settings.language.restartTitle"),
            isPresented: $showRestartAlert
        ) {
            Button(String(localized: "OK"), role: .cancel) { }
        } message: {
            Text(String(localized: "settings.language.restartMessage"))
        }
    }
}
