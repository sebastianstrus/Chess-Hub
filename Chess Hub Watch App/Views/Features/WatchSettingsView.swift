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
                        Text(subs.isPremium ? L("premium.status.active") : L("premium.status.free"))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(DS.Colors.textPrimary)
                        Text(subs.isPremium ? L("premium.status.activeSubtitle") : L("premium.status.freeSubtitle"))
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
                    Text(L("settings.boardTheme"))
                }

                Picker(selection: $appState.pieceSet) {
                    ForEach(DS.PieceSet.allCases) { set in
                        Text(set.displayName).tag(set)
                    }
                } label: {
                    Text(L("settings.pieceSet"))
                }
            }

            Section {
                Toggle(L("settings.sound"), isOn: $appState.soundEnabled)
                if appState.soundEnabled {
                    Toggle(L("settings.sound.success"), isOn: $appState.successSoundEnabled)
                    Toggle(L("settings.sound.failure"), isOn: $appState.failureSoundEnabled)
                }
                Toggle(L("settings.autoAdvance"), isOn: $appState.autoAdvanceEnabled)
            }

            Section {
                NavigationLink {
                    WatchStatisticsView()
                } label: {
                    Label(L("settings.statistics"), systemImage: "chart.bar.fill")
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
                            Text(L("settings.language"))
                                .font(.system(size: 13, weight: .medium))
                            Text(LanguageManager.shared.displayName)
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

// MARK: - Language Picker

struct WatchLanguagePickerView: View {
    var body: some View {
        List {
            Section {
                Button {
                    LanguageManager.shared.language = nil
                } label: {
                    HStack {
                        Text(L("settings.language.system"))
                            .foregroundStyle(DS.Colors.textPrimary)
                        Spacer()
                        if LanguageManager.shared.language == nil {
                            Image(systemName: "checkmark")
                                .foregroundStyle(DS.Colors.gold)
                        }
                    }
                }
                .buttonStyle(.plain)
            }

            Section {
                ForEach(AppLanguage.allCases) { lang in
                    Button {
                        LanguageManager.shared.language = lang
                    } label: {
                        HStack {
                            Text(lang.displayName)
                                .foregroundStyle(DS.Colors.textPrimary)
                            Spacer()
                            if LanguageManager.shared.language == lang {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(DS.Colors.gold)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .navigationTitle(L("settings.language"))
    }
}
