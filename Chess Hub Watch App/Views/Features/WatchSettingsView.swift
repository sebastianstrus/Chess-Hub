import SwiftUI

struct WatchSettingsView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(PuzzleStore.self) private var store

    var body: some View {
        List {
            Section("Board") {
                Picker(selection: $appState.boardTheme) {
                    ForEach(DS.BoardTheme.allCases) { theme in
                        Text(theme.displayName).tag(theme)
                    }
                } label: {
                    Text("Theme")
                }
            }

            Section("Pieces") {
                Picker(selection: $appState.pieceSet) {
                    ForEach(DS.PieceSet.allCases) { set in
                        Text(set.displayName).tag(set)
                    }
                } label: {
                    Text("Piece Set")
                }
            }

            Section("Gameplay") {
                Toggle("Sound", isOn: $appState.soundEnabled)
                Toggle("Success Sound", isOn: $appState.successSoundEnabled)
                Toggle("Failure Sound", isOn: $appState.failureSoundEnabled)
                Toggle("Auto Advance", isOn: $appState.autoAdvanceEnabled)
            }

            Section("Progress") {
                HStack {
                    Text("Solved")
                    Spacer()
                    Text("\(store.totalSolved)")
                        .foregroundStyle(DS.Colors.textTertiary)
                        .font(.system(.body, design: .monospaced))
                }
                HStack {
                    Text("Favorites")
                    Spacer()
                    Text("\(store.totalFavorites)")
                        .foregroundStyle(DS.Colors.textTertiary)
                        .font(.system(.body, design: .monospaced))
                }
                Button(role: .destructive) {
                    store.resetProgress()
                } label: {
                    Text("Reset Progress")
                }
            }
        }
        .navigationTitle("Settings")
    }
}
