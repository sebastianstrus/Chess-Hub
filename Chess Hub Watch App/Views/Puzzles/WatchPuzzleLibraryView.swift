import SwiftUI

struct WatchPuzzleLibraryView: View {
    @Environment(PuzzleStore.self) private var store
    @Environment(SubscriptionManager.self) private var subs
    @State private var showLockedAlert = false

    var body: some View {
        List {
            ForEach(PuzzleTheme.browsable) { theme in
                let locked = theme.isPremium && !subs.isPremium
                if locked {
                    Button {
                        showLockedAlert = true
                    } label: {
                        row(for: theme, locked: true)
                    }
                    .buttonStyle(.plain)
                } else {
                    NavigationLink {
                        WatchPuzzleListView(theme: theme)
                    } label: {
                        row(for: theme, locked: false)
                    }
                }
            }
        }
        .navigationTitle("Puzzles")
        .alert(String(localized: "premium.lockedAlert.title"), isPresented: $showLockedAlert) {
            Button(String(localized: "OK"), role: .cancel) { }
        } message: {
            Text(String(localized: "premium.lockedAlert.message"))
        }
    }

    private func row(for theme: PuzzleTheme, locked: Bool) -> some View {
        HStack(spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 6)
                    .fill(LinearGradient(colors: theme.gradient,
                                         startPoint: .topLeading,
                                         endPoint: .bottomTrailing))
                    .frame(width: 28, height: 28)
                Image(systemName: theme.icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
            }
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    Text(theme.localizedName)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(DS.Colors.textPrimary)
                        .lineLimit(1)
                    if locked {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(DS.Colors.gold)
                    }
                }
                Text("\(store.solvedCount(forTheme: theme)) / \(store.totalCount(forTheme: theme))")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(DS.Colors.textTertiary)
            }
        }
        .padding(.vertical, 2)
        .opacity(locked ? 0.7 : 1.0)
    }
}
