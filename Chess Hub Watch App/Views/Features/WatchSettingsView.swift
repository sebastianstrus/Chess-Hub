import SwiftUI

struct WatchSettingsView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(PuzzleStore.self) private var store

    var body: some View {
        List {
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
                HStack {
                    Image(systemName: "globe")
                        .foregroundStyle(DS.Colors.gold)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(String(localized: "settings.language"))
                            .font(.system(size: 13, weight: .medium))
                        Text(currentLanguageName)
                            .font(.system(size: 11))
                            .foregroundStyle(DS.Colors.textTertiary)
                    }
                }
            }
        }
        .navigationTitle("Settings")
    }

    private var currentLanguageName: String {
        let languageCode = Locale.current.language.languageCode?.identifier ?? "en"
        let names: [String: String] = [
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
        return names[languageCode] ?? "English"
    }
}
