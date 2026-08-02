import SwiftUI

struct PuzzleLibraryView: View {
    @Environment(PuzzleStore.self) private var store
    @Environment(SubscriptionManager.self) private var subs
    @State private var searchText = ""
    @State private var showFindByIDSheet = false
    @State private var foundPuzzleID: String?
    @State private var showPaywall = false

    var body: some View {
        NavigationStack {
            ZStack {
                DS.Colors.background.ignoresSafeArea()
                ScrollView(showsIndicators: false) {
                    VStack(spacing: DS.Spacing.lg) {
                        SearchBar(text: $searchText)
                            .padding(.horizontal, DS.Spacing.lg)
                            .padding(.top, DS.Spacing.md)

                        LazyVStack(spacing: DS.Spacing.md) {
                            ForEach(filteredThemes) { theme in
                                let locked = theme.isPremium && !subs.isPremium
                                if locked {
                                    Button {
                                        showPaywall = true
                                    } label: {
                                        CategoryListRow(theme: theme, count: store.totalCount(forTheme: theme), isLocked: true)
                                    }
                                    .buttonStyle(.plain)
                                } else {
                                    NavigationLink(destination: PuzzleListView(theme: theme)) {
                                        CategoryListRow(theme: theme, count: store.totalCount(forTheme: theme), isLocked: false)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(.horizontal, DS.Spacing.lg)
                        .padding(.bottom, DS.Spacing.xxxl)
                    }
                }
            }
            .simultaneousGesture(
                TapGesture().onEnded {
                    UIApplication.shared.sendAction(
                        #selector(UIResponder.resignFirstResponder),
                        to: nil, from: nil, for: nil
                    )
                }
            )
            .navigationTitle("Puzzles")
            .navigationBarTitleDisplayMode(.large)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    FindByIDToolbarButton {
                        if subs.isPremium {
                            showFindByIDSheet = true
                        } else {
                            showPaywall = true
                        }
                    }
                }
            }
            .sheet(isPresented: $showFindByIDSheet) {
                FindPuzzleByIDSheet { id in
                    foundPuzzleID = id
                }
                .environment(store)
                .presentationDetents([.height(320)])
                .presentationDragIndicator(.visible)
            }
            .navigationDestination(item: $foundPuzzleID) { id in
                if let puzzle = store.puzzle(byID: id) {
                    PuzzleSolverView(puzzle: puzzle)
                }
            }
            .fullScreenCover(isPresented: $showPaywall) {
                PaywallView()
                    .environment(subs)
            }
        }
    }

    private var filteredThemes: [PuzzleTheme] {
        guard !searchText.isEmpty else { return PuzzleTheme.browsable }
        return PuzzleTheme.browsable.filter {
            $0.localizedName.localizedCaseInsensitiveContains(searchText) ||
            $0.description.localizedCaseInsensitiveContains(searchText)
        }
    }
}

// MARK: - Find by ID Toolbar Button
struct FindByIDToolbarButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(DS.Colors.gold)
        }
        .accessibilityLabel(Text(String(localized: "Find Puzzle by ID")))
    }
}

// MARK: - Find Puzzle by ID Sheet
struct FindPuzzleByIDSheet: View {
    @Environment(PuzzleStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var inputID: String = ""
    @State private var errorMessage: String?
    @FocusState private var isFieldFocused: Bool

    let onFound: (String) -> Void

    var body: some View {
        NavigationStack {
            ZStack {
                DS.Colors.background.ignoresSafeArea()

                VStack(alignment: .leading, spacing: DS.Spacing.lg) {
                    Text(String(localized: "Enter the puzzle ID to open it directly."))
                        .font(.system(size: 14))
                        .foregroundColor(DS.Colors.textSecondary)

                    HStack(spacing: DS.Spacing.sm) {
                        Image(systemName: "number")
                            .font(.system(size: 15))
                            .foregroundColor(DS.Colors.textTertiary)
                        TextField(String(localized: "Puzzle ID"), text: $inputID)
                            .font(.system(size: 15))
                            .foregroundColor(DS.Colors.textPrimary)
                            .tint(DS.Colors.gold)
                            .autocorrectionDisabled(true)
                            .textInputAutocapitalization(.never)
                            .submitLabel(.go)
                            .focused($isFieldFocused)
                            .onSubmit { submit() }
                            .onChange(of: inputID) { errorMessage = nil }
                        if !inputID.isEmpty {
                            Button(action: { inputID = "" }) {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 15))
                                    .foregroundColor(DS.Colors.textTertiary)
                            }
                        }
                    }
                    .padding(.horizontal, DS.Spacing.md)
                    .frame(height: 48)
                    .background(DS.Colors.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: DS.Radius.full))
                    .overlay(
                        RoundedRectangle(cornerRadius: DS.Radius.full)
                            .strokeBorder(errorMessage == nil ? DS.Colors.border : DS.Colors.danger.opacity(0.6), lineWidth: 1)
                    )

                    if let errorMessage {
                        HStack(spacing: 6) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.system(size: 12))
                            Text(errorMessage)
                                .font(.system(size: 13))
                        }
                        .foregroundColor(DS.Colors.danger)
                    }

                    Button(action: submit) {
                        HStack {
                            Spacer()
                            Text(String(localized: "Search"))
                                .font(.system(size: 16, weight: .semibold))
                            Spacer()
                        }
                        .padding(.vertical, DS.Spacing.md)
                        .background(
                            LinearGradient(
                                colors: [DS.Colors.gold, DS.Colors.goldDark],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .foregroundColor(DS.Colors.background)
                        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
                        .opacity(inputID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.5 : 1)
                    }
                    .disabled(inputID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    Spacer()
                }
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.top, DS.Spacing.lg)
            }
            .navigationTitle(String(localized: "Find Puzzle by ID"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(String(localized: "Cancel")) { dismiss() }
                        .foregroundColor(DS.Colors.gold)
                }
            }
            .onAppear { isFieldFocused = true }
        }
    }

    private func submit() {
        let trimmed = inputID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if let puzzle = store.puzzle(byID: trimmed) {
            dismiss()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                onFound(puzzle.id)
            }
        } else {
            errorMessage = String(localized: "No puzzle found with ID \"\(trimmed)\".")
        }
    }
}

// MARK: - Search Bar
struct SearchBar: View {
    @Binding var text: String
    var body: some View {
        HStack(spacing: DS.Spacing.sm) {
            Image(systemName: "magnifyingglass").font(.system(size: 15))
                .foregroundColor(DS.Colors.textTertiary)
            TextField("Search categories…", text: $text)
                .font(.system(size: 15)).foregroundColor(DS.Colors.textPrimary).tint(DS.Colors.gold)
            if !text.isEmpty {
                Button(action: { text = "" }) {
                    Image(systemName: "xmark.circle.fill").font(.system(size: 15))
                        .foregroundColor(DS.Colors.textTertiary)
                }
            }
        }
        .padding(.horizontal, DS.Spacing.md).frame(height: 44)
        .background(DS.Colors.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.full))
        .overlay(RoundedRectangle(cornerRadius: DS.Radius.full).strokeBorder(DS.Colors.border, lineWidth: 1))
    }
}

// MARK: - Category List Row
struct CategoryListRow: View {
    let theme: PuzzleTheme
    let count: Int
    var isLocked: Bool = false

    var body: some View {
        HStack(spacing: DS.Spacing.md) {
            ZStack {
                RoundedRectangle(cornerRadius: DS.Radius.md)
                    .fill(LinearGradient(colors: theme.gradient, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 52, height: 52)
                    .shadow(color: theme.gradient[0].opacity(0.4), radius: 8, x: 0, y: 4)
                Image(systemName: theme.icon).font(.system(size: 22, weight: .semibold)).foregroundColor(.white)
            }
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(theme.localizedName).font(.system(size: 16, weight: .semibold)).foregroundColor(DS.Colors.textPrimary)
                    if isLocked {
                        PremiumBadge()
                    }
                }
                Text(theme.description).font(.system(size: 13)).foregroundColor(DS.Colors.textTertiary).lineLimit(1)
            }
            Spacer()
            if isLocked {
                Image(systemName: "lock.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(DS.Colors.gold)
            } else {
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(count)").font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundColor(theme.gradient[0])
                    HStack(spacing: 2) {
                        Text(theme.difficulty).font(.system(size: 11)).foregroundColor(DS.Colors.textTertiary)
                        Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold))
                            .foregroundColor(DS.Colors.textTertiary)
                    }
                }
            }
        }
        .padding(DS.Spacing.md).background(DS.Colors.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.lg))
        .overlay(RoundedRectangle(cornerRadius: DS.Radius.lg).strokeBorder(
            isLocked ? DS.Colors.gold.opacity(0.35) : DS.Colors.border,
            lineWidth: 1)
        )
        .opacity(isLocked ? 0.85 : 1.0)
    }
}

// MARK: - Premium Badge
struct PremiumBadge: View {
    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "crown.fill")
                .font(.system(size: 8, weight: .bold))
            Text(String(localized: "PRO"))
                .font(.system(size: 9, weight: .bold))
                .tracking(0.8)
        }
        .foregroundColor(DS.Colors.gold)
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(DS.Colors.gold.opacity(0.12))
        .clipShape(Capsule())
        .overlay(Capsule().strokeBorder(DS.Colors.gold.opacity(0.4), lineWidth: 1))
    }
}
