import SwiftUI

struct WatchPuzzleLibraryView: View {
    @Environment(PuzzleStore.self) private var store

    var body: some View {
        List {
            ForEach(PuzzleTheme.browsable) { theme in
                NavigationLink {
                    WatchPuzzleListView(theme: theme)
                } label: {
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
                            Text(theme.localizedName)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(DS.Colors.textPrimary)
                                .lineLimit(1)
                            Text("\(store.solvedCount(forTheme: theme)) / \(store.totalCount(forTheme: theme))")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(DS.Colors.textTertiary)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .navigationTitle("Puzzles")
    }
}
