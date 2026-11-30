import SwiftUI

struct WatchSettingsView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(PuzzleStore.self) private var store
    @Environment(SubscriptionManager.self) private var subs
    @State private var showPermissionDeniedAlert = false

    var body: some View {
        ZStack {
            LinearGradient(colors: [DS.Colors.gradientTop, DS.Colors.gradientBottom],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 10) {
                    premiumCard

                    WatchSettingsSection(title: L("settings.boardTheme")) {
                        NavigationLink {
                            WatchBoardThemePickerView()
                        } label: {
                            HStack(spacing: 8) {
                                BoardThemeSwatch(theme: appState.boardTheme)
                                    .frame(width: 26, height: 26)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(L("settings.boardTheme")).font(.system(size: 13, weight: .medium)).foregroundStyle(DS.Colors.textPrimary)
                                    Text(appState.boardTheme.displayName).font(.system(size: 10)).foregroundStyle(DS.Colors.textTertiary)
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.forward")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(DS.Colors.textTertiary)
                            }
                        }
                        .buttonStyle(.plain)

                        Divider().background(DS.Colors.border)

                        NavigationLink {
                            WatchPieceSetPickerView()
                        } label: {
                            HStack(spacing: 8) {
                                PieceSetSwatch(pieceSet: appState.pieceSet, boardTheme: appState.boardTheme)
                                    .frame(width: 26, height: 26)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(L("settings.pieceSet")).font(.system(size: 13, weight: .medium)).foregroundStyle(DS.Colors.textPrimary)
                                    Text(appState.pieceSet.displayName).font(.system(size: 10)).foregroundStyle(DS.Colors.textTertiary)
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.forward")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(DS.Colors.textTertiary)
                            }
                        }
                        .buttonStyle(.plain)
                    }

                    WatchSettingsSection(title: L("settings.dailyReminder")) {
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
                            Text(L("settings.dailyReminder")).font(.system(size: 13))
                        }
                        .tint(DS.Colors.gold)

                        if appState.dailyReminderEnabled {
                            Divider().background(DS.Colors.border)

                            VStack(alignment: .leading, spacing: 6) {
                                Text(L("settings.reminderTime")).font(.system(size: 13))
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
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }

                    WatchSettingsSection(title: L("settings.sound")) {
                        Toggle(isOn: $appState.soundEnabled) {
                            Text(L("settings.sound")).font(.system(size: 13))
                        }
                        .tint(DS.Colors.gold)

                        if appState.soundEnabled {
                            Divider().background(DS.Colors.border)

                            Toggle(isOn: $appState.successSoundEnabled) {
                                Text(L("settings.sound.success")).font(.system(size: 13))
                            }
                            .tint(DS.Colors.gold)

                            Toggle(isOn: $appState.failureSoundEnabled) {
                                Text(L("settings.sound.failure")).font(.system(size: 13))
                            }
                            .tint(DS.Colors.gold)
                        }
                    }

                    WatchSettingsSection(title: L("settings.autoAdvance")) {
                        Toggle(isOn: $appState.autoAdvanceEnabled) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(L("settings.autoAdvance")).font(.system(size: 13))
                                Text(L("settings.autoAdvance.description"))
                                    .font(.system(size: 10))
                                    .foregroundStyle(DS.Colors.textTertiary)
                            }
                        }
                        .tint(DS.Colors.gold)
                    }

                    WatchSettingsSection {
                        NavigationLink {
                            WatchStatisticsView()
                        } label: {
                            settingsRow(icon: "chart.bar.fill", title: L("settings.statistics"))
                        }
                        .buttonStyle(.plain)
                    }

                    WatchSettingsSection {
                        NavigationLink {
                            WatchLanguagePickerView()
                        } label: {
                            settingsRow(icon: "globe", title: L("settings.language"), subtitle: LanguageManager.shared.displayName)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 6)
                .padding(.top, 4)
                .padding(.bottom, 12)
            }
        }
        .navigationTitle(L("tab.settings"))
        .alert(L("settings.permissionDenied.title"), isPresented: $showPermissionDeniedAlert) {
            Button(L("settings.cancel"), role: .cancel) { }
        } message: {
            Text(L("settings.permissionDenied.message.watch"))
        }
    }

    private func settingsRow(icon: String, title: String, subtitle: String? = nil) -> some View {
        HStack(spacing: 8) {
            ZStack {
                Circle().fill(DS.Colors.gold.opacity(0.15)).frame(width: 26, height: 26)
                Image(systemName: icon).font(.system(size: 12, weight: .semibold)).foregroundStyle(DS.Colors.gold)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 13, weight: .medium)).foregroundStyle(DS.Colors.textPrimary)
                if let subtitle {
                    Text(subtitle).font(.system(size: 10)).foregroundStyle(DS.Colors.textTertiary)
                }
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.forward")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(DS.Colors.textTertiary)
        }
    }

    private var premiumCard: some View {
        HStack(spacing: 8) {
            ZStack {
                if subs.isPremium {
                    Circle().fill(DS.Colors.gold.opacity(0.15)).frame(width: 32, height: 32)
                        .overlay(Circle().strokeBorder(DS.Colors.gold.opacity(0.4), lineWidth: 1))
                } else {
                    Circle()
                        .fill(LinearGradient(colors: [DS.Colors.goldLight, DS.Colors.gold],
                                              startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 32, height: 32)
                }
                Image(systemName: subs.isPremium ? "crown.fill" : "lock.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(subs.isPremium ? DS.Colors.gold : DS.Colors.background)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(subs.isPremium ? L("premium.status.active") : L("premium.status.free"))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(DS.Colors.textPrimary)
                Text(subs.isPremium ? L("premium.status.activeSubtitle") : L("premium.status.freeSubtitle"))
                    .font(.system(size: 10))
                    .foregroundStyle(DS.Colors.textTertiary)
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(DS.Colors.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
        .overlay(
            RoundedRectangle(cornerRadius: DS.Radius.md)
                .strokeBorder(
                    LinearGradient(colors: [DS.Colors.goldLight.opacity(0.5), DS.Colors.goldDark.opacity(0.15)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 1
                )
        )
    }
}

// MARK: - Settings Section

private struct WatchSettingsSection<Content: View>: View {
    var title: String? = nil
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let title {
                Text(title)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(DS.Colors.textTertiary)
                    .tracking(0.5)
                    .padding(.horizontal, 4)
            }
            VStack(alignment: .leading, spacing: 10) {
                content
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(DS.Colors.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
        }
    }
}

// MARK: - Board Theme Swatch

struct BoardThemeSwatch: View {
    let theme: DS.BoardTheme

    var body: some View {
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
        .clipShape(RoundedRectangle(cornerRadius: 5))
        .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(DS.Colors.border, lineWidth: 0.5))
    }
}

// MARK: - Piece Set Swatch

struct PieceSetSwatch: View {
    let pieceSet: DS.PieceSet
    let boardTheme: DS.BoardTheme

    var body: some View {
        ZStack {
            HStack(spacing: 0) {
                Rectangle().fill(boardTheme.lightSquare)
                Rectangle().fill(boardTheme.darkSquare)
            }
            HStack(spacing: 0) {
                Image(pieceSet.assetName(colorChar: "w", typeChar: "K"))
                    .resizable().scaledToFit().padding(2)
                Image(pieceSet.assetName(colorChar: "b", typeChar: "K"))
                    .resizable().scaledToFit().padding(2)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 5))
        .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(DS.Colors.border, lineWidth: 0.5))
    }
}

// MARK: - Board Theme Picker

struct WatchBoardThemePickerView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        List {
            ForEach(DS.BoardTheme.allCases) { theme in
                let isSelected = appState.boardTheme == theme
                Button {
                    appState.boardTheme = theme
                } label: {
                    HStack(spacing: 10) {
                        BoardThemeSwatch(theme: theme)
                            .frame(width: 30, height: 30)
                            .overlay(
                                RoundedRectangle(cornerRadius: 5)
                                    .strokeBorder(isSelected ? DS.Colors.gold : .clear, lineWidth: 2)
                            )
                        Text(theme.displayName)
                            .foregroundStyle(DS.Colors.textPrimary)
                        Spacer(minLength: 0)
                        if isSelected {
                            Image(systemName: "checkmark")
                                .foregroundStyle(DS.Colors.gold)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .navigationTitle(L("settings.boardTheme"))
    }
}

// MARK: - Piece Set Picker

struct WatchPieceSetPickerView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        List {
            ForEach(DS.PieceSet.allCases) { set in
                let isSelected = appState.pieceSet == set
                Button {
                    appState.pieceSet = set
                } label: {
                    HStack(spacing: 10) {
                        PieceSetSwatch(pieceSet: set, boardTheme: appState.boardTheme)
                            .frame(width: 30, height: 30)
                            .overlay(
                                RoundedRectangle(cornerRadius: 5)
                                    .strokeBorder(isSelected ? DS.Colors.gold : .clear, lineWidth: 2)
                            )
                        Text(set.displayName)
                            .foregroundStyle(DS.Colors.textPrimary)
                        Spacer(minLength: 0)
                        if isSelected {
                            Image(systemName: "checkmark")
                                .foregroundStyle(DS.Colors.gold)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .navigationTitle(L("settings.pieceSet"))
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
                ForEach(AppLanguage.sortedCases) { lang in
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
