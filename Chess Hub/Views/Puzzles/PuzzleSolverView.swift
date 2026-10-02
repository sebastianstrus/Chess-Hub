import SwiftUI
import ChessKit
import UIKit

// MARK: - Puzzle Solver View

struct PuzzleSolverView: View {
    @Environment(PuzzleStore.self) private var store
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    let initialPuzzle: Puzzle
    let theme: PuzzleTheme?

    @State private var currentPuzzle: Puzzle
    @State private var solveState: SolveState = .playing
    @State private var moveHistory: [MoveResult] = []
    @State private var boardID = UUID()   // force board reset on retry
    @State private var appeared = false
    @State private var tabBarHidden = false
    /// Whether the hint (source-square highlight) is currently shown for
    /// the current expected move. Resets whenever the puzzle advances.
    @State private var showHint: Bool = false
    
    init(puzzle: Puzzle, theme: PuzzleTheme? = nil) {
        self.initialPuzzle = puzzle
        self.theme = theme
        self._currentPuzzle = State(initialValue: puzzle)
    }
    
    var puzzle: Puzzle { currentPuzzle }

    enum SolveState {
        case playing
        case solved
        case failed
    }

    struct MoveResult: Identifiable {
        let id = UUID()
        let moveIndex: Int
        let correct: Bool
    }

    var isFav: Bool { store.isFavorite(puzzle.id) }
    var playerMovesCount: Int { (puzzle.playerMoves.count + 1) / 2 }

    var body: some View {
        ZStack {
            DS.Colors.background.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: DS.Spacing.lg) {

                    // Status banner
                    statusBanner
                        .padding(.horizontal, DS.Spacing.lg)
                        .padding(.top, DS.Spacing.md)

                    // Board
                    LiveChessBoardView(puzzle: puzzle, showHint: $showHint) { correct in
                        handleMoveResult(correct: correct)
                    }
                    .id(boardID)
                    .clipped()
                    .overlay(
                        Rectangle()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [DS.Colors.goldLight.opacity(0.4), DS.Colors.goldDark.opacity(0.15)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1.5
                            )
                    )
                    .shadow(color: .black.opacity(0.4), radius: 20, x: 0, y: 8)

                    // Puzzle info & controls
                    puzzleInfoPanel
                        .padding(.horizontal, DS.Spacing.lg)

                    // Move progress
                    moveProgressView
                        .padding(.horizontal, DS.Spacing.lg)

                    // Themes
                    themesRow
                        .padding(.horizontal, DS.Spacing.lg)
                        .padding(.bottom, DS.Spacing.xxxl)
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar(tabBarHidden ? .hidden : .visible, for: .tabBar)
        .animation(.easeInOut(duration: 0.3), value: tabBarHidden)
        .onAppear {
            tabBarHidden = true
        }
        .onDisappear {
            tabBarHidden = false
        }
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    useHint()
                } label: {
                    Image(systemName: showHint ? "lightbulb.fill" : "lightbulb")
                        .foregroundColor(showHint ? DS.Colors.gold : DS.Colors.textSecondary)
                }
                .disabled(!hintAvailable || showHint)
            }
            ToolbarItem(placement: .principal) {
                VStack(spacing: 1) {
                    Text("Puzzle #\(puzzle.id)")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(DS.Colors.textSecondary)
                    Text("Rating \(puzzle.rating)")
                        .font(.system(size: 10))
                        .foregroundColor(DS.Colors.textTertiary)
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                HStack(spacing: DS.Spacing.md) {
                    NavigationLink {
                        PuzzleARView(puzzle: puzzle, theme: theme)
                    } label: {
                        Image(systemName: "arkit")
                            .foregroundColor(DS.Colors.textSecondary)
                    }
                    Button {
                        store.toggleFavorite(puzzle.id)
                    } label: {
                        Image(systemName: isFav ? "heart.fill" : "heart")
                            .foregroundColor(isFav ? DS.Colors.danger : DS.Colors.textSecondary)
                    }
                }
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.4).delay(0.1)) { appeared = true }
        }
        .disableSwipeBack()
    }

    // MARK: - Status Banner

    @ViewBuilder
    private var statusBanner: some View {
        switch solveState {
        case .playing:
            HStack(spacing: DS.Spacing.sm) {
                Image(systemName: puzzle.playerIsWhite ? "circle.fill" : "circle")
                    .font(.system(size: 14))
                    .foregroundColor(puzzle.playerIsWhite ? .white : DS.Colors.textTertiary)
                Text(puzzle.playerIsWhite ? "White to move" : "Black to move")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(DS.Colors.textPrimary)
                Spacer()
                HStack(spacing: 4) {
                    Image(systemName: "arrow.right.circle.fill")
                        .font(.system(size: 12))
                        .foregroundColor(DS.Colors.gold)
                    Text("Find \(playerMovesCount) move\(playerMovesCount == 1 ? "" : "s")")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(DS.Colors.textSecondary)
                }
            }
            .frame(minHeight: 36)
            .padding(DS.Spacing.md)
            .background(DS.Colors.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
            .overlay(RoundedRectangle(cornerRadius: DS.Radius.md).strokeBorder(DS.Colors.border, lineWidth: 1))

        case .solved:
            HStack(spacing: DS.Spacing.sm) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 20))
                    .foregroundColor(DS.Colors.success)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Puzzle Solved!")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(DS.Colors.success)
                    Text("Excellent calculation")
                        .font(.system(size: 12))
                        .foregroundColor(DS.Colors.textTertiary)
                }
                Spacer()

                let nextPuzzle = store.nextPuzzle(after: puzzle, in: theme)
                let autoAdvancing = appState.autoAdvanceEnabled && nextPuzzle != nil

                if !autoAdvancing {
                    HStack(spacing: DS.Spacing.sm) {
                        Button { resetPuzzle() } label: {
                            Image(systemName: "arrow.counterclockwise")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(DS.Colors.textSecondary)
                                .frame(width: 36, height: 36)
                                .background(DS.Colors.surfaceElevated)
                                .clipShape(Circle())
                                .overlay(Circle().strokeBorder(DS.Colors.border, lineWidth: 1))
                        }

                        if let nextPuzzle {
                            Button { loadNextPuzzle(nextPuzzle) } label: {
                                Image(systemName: "arrow.right")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundColor(.white)
                                    .frame(width: 36, height: 36)
                                    .background(DS.Colors.success)
                                    .clipShape(Circle())
                            }
                        }
                    }
                }
            }
            .frame(minHeight: 36)
            .padding(DS.Spacing.md)
            .background(DS.Colors.success.opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
            .overlay(RoundedRectangle(cornerRadius: DS.Radius.md).strokeBorder(DS.Colors.success.opacity(0.3), lineWidth: 1))
            .transition(.asymmetric(insertion: .scale(scale: 0.95).combined(with: .opacity), removal: .opacity))

        case .failed:
            HStack(spacing: DS.Spacing.sm) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 20))
                    .foregroundColor(DS.Colors.danger)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Incorrect Move")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(DS.Colors.danger)
                    Text("Study the position and try again")
                        .font(.system(size: 12))
                        .foregroundColor(DS.Colors.textTertiary)
                }
                Spacer()
                Button { resetPuzzle() } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(DS.Colors.textSecondary)
                        .frame(width: 36, height: 36)
                        .background(DS.Colors.surfaceElevated)
                        .clipShape(Circle())
                        .overlay(Circle().strokeBorder(DS.Colors.border, lineWidth: 1))
                }
            }
            .frame(minHeight: 36)
            .padding(DS.Spacing.md)
            .background(DS.Colors.danger.opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
            .overlay(RoundedRectangle(cornerRadius: DS.Radius.md).strokeBorder(DS.Colors.danger.opacity(0.3), lineWidth: 1))
            .transition(.asymmetric(insertion: .scale(scale: 0.95).combined(with: .opacity), removal: .opacity))
        }
    }

    // MARK: - Hint

    /// True while there is still a player move left to hint at in the
    /// current puzzle position.
    private var hintAvailable: Bool {
        let correctMoves = moveHistory.filter { $0.correct }.count
        return correctMoves * 2 < puzzle.playerMoves.count
    }

    private func useHint() {
        guard hintAvailable, !showHint else { return }
        store.recordHintUsed()
        withAnimation(.easeInOut(duration: 0.2)) {
            showHint = true
        }
    }

    // MARK: - Puzzle Info Panel

    private var puzzleInfoPanel: some View {
        HStack(spacing: DS.Spacing.md) {
            // Rating
            VStack(spacing: 2) {
                Text("\(puzzle.rating)")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundColor(puzzle.rating.difficultyColor)
                Text("Rating")
                    .font(.system(size: 11))
                    .foregroundColor(DS.Colors.textTertiary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, DS.Spacing.md)
            .background(DS.Colors.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
            .overlay(RoundedRectangle(cornerRadius: DS.Radius.md).strokeBorder(DS.Colors.border, lineWidth: 1))

            // Moves to find
            VStack(spacing: 2) {
                Text("\(puzzle.playerMoves.count)")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundColor(DS.Colors.gold)
                Text("Moves")
                    .font(.system(size: 11))
                    .foregroundColor(DS.Colors.textTertiary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, DS.Spacing.md)
            .background(DS.Colors.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
            .overlay(RoundedRectangle(cornerRadius: DS.Radius.md).strokeBorder(DS.Colors.border, lineWidth: 1))

            // Popularity
            VStack(spacing: 2) {
                Text((Double(puzzle.popularity) / 100.0).formatted(.percent))
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundColor(DS.Colors.textPrimary)
                Text("Popularity")
                    .font(.system(size: 11))
                    .foregroundColor(DS.Colors.textTertiary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, DS.Spacing.md)
            .background(DS.Colors.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
            .overlay(RoundedRectangle(cornerRadius: DS.Radius.md).strokeBorder(DS.Colors.border, lineWidth: 1))
        }
    }

    // MARK: - Move Progress

    @ViewBuilder
    private var moveProgressView: some View {
        let playerMoveCount = puzzle.playerMoves.filter { _ in true }.count
        let movesCompleted = moveHistory.filter { $0.correct }.count

        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            HStack {
                Text("Progress")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(DS.Colors.textSecondary)
                Spacer()
                Text("\(movesCompleted) / \((playerMoveCount + 1) / 2)")
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .foregroundColor(DS.Colors.textTertiary)
            }

            HStack(spacing: DS.Spacing.xs) {
                // Each dot = one player move in the solution
                ForEach(0..<((playerMoveCount + 1) / 2), id: \.self) { i in
                    let correctMoves = moveHistory.filter { $0.correct }.count
                    Capsule()
                        .fill(i < correctMoves ? DS.Colors.success : DS.Colors.border)
                        .frame(height: 6)
                        .animation(.spring(response: 0.3), value: correctMoves)
                }
            }
        }
        .padding(DS.Spacing.md)
        .background(DS.Colors.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
        .overlay(RoundedRectangle(cornerRadius: DS.Radius.md).strokeBorder(DS.Colors.border, lineWidth: 1))
    }

    // MARK: - Themes Row

    private var themesRow: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            Text("Themes")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(DS.Colors.textSecondary)

            FlowLayout(spacing: DS.Spacing.sm) {
                ForEach(puzzle.themes, id: \.self) { theme in
                    Text(theme.localizedPuzzleThemeName)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(DS.Colors.textTertiary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(DS.Colors.surfaceElevated)
                        .clipShape(Capsule())
                        .overlay(Capsule().strokeBorder(DS.Colors.border, lineWidth: 1))
                }
            }
        }
        .padding(DS.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DS.Colors.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
        .overlay(RoundedRectangle(cornerRadius: DS.Radius.md).strokeBorder(DS.Colors.border, lineWidth: 1))
    }

    // MARK: - Logic

    private func handleMoveResult(correct: Bool) {
        let idx = moveHistory.count
        withAnimation(.spring(response: 0.3)) {
            moveHistory.append(MoveResult(moveIndex: idx, correct: correct))
        }

        store.recordMoveAttempt(correct: correct)

        if correct {
            // The expected move changes — hide any active hint so the user
            // starts fresh for the next move.
            withAnimation(.easeInOut(duration: 0.2)) {
                showHint = false
            }
            // Count how many player moves we need (every other move starting from index 0 of playerMoves)
            let totalPlayerMoves = (puzzle.playerMoves.count + 1) / 2
            let correctCount = moveHistory.filter { $0.correct }.count
            if correctCount >= totalPlayerMoves {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.8).delay(0.6)) {
                    solveState = .solved
                }
                store.markSolved(puzzle.id)

                let scene = UIApplication.shared.connectedScenes
                    .first { $0.activationState == .foregroundActive } as? UIWindowScene
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    ReviewManager.puzzleSolved(in: scene)
                }

                if appState.autoAdvanceEnabled,
                   let nextPuzzle = store.nextPuzzle(after: puzzle, in: theme) {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                        guard solveState == .solved, currentPuzzle.id == puzzle.id else { return }
                        loadNextPuzzle(nextPuzzle)
                    }
                }
            }
        } else {
            withAnimation(.spring(response: 0.3)) {
                solveState = .failed
            }
        }
    }

    private func resetPuzzle() {
        moveHistory = []
        boardID = UUID()
        showHint = false
        withAnimation(.easeInOut(duration: 0.3)) {
            solveState = .playing
        }
    }

    private func loadNextPuzzle(_ nextPuzzle: Puzzle) {
        currentPuzzle = nextPuzzle
        moveHistory = []
        boardID = UUID()
        showHint = false
        withAnimation(.easeInOut(duration: 0.3)) {
            solveState = .playing
        }
    }
}

// MARK: - FlowLayout (wrapping HStack)

struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var height: CGFloat = 0
        var x: CGFloat = 0
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > width && x > 0 {
                height += rowHeight + spacing
                x = 0
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        height += rowHeight
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX && x > bounds.minX {
                y += rowHeight + spacing
                x = bounds.minX
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

// MARK: - String helpers

extension String {
    func camelCaseToWords() -> String {
        var result = ""
        var previous: Unicode.Scalar?
        for scalar in unicodeScalars {
            if let prev = previous {
                let prevIsLower = CharacterSet.lowercaseLetters.contains(prev)
                let prevIsLetter = CharacterSet.letters.contains(prev)
                let prevIsDigit = CharacterSet.decimalDigits.contains(prev)
                let currIsUpper = CharacterSet.uppercaseLetters.contains(scalar)
                let currIsLetter = CharacterSet.letters.contains(scalar)
                let currIsDigit = CharacterSet.decimalDigits.contains(scalar)

                if (prevIsLower && currIsUpper)
                    || (prevIsLetter && currIsDigit)
                    || (prevIsDigit && currIsLetter) {
                    result += " "
                }
            }
            result += String(scalar)
            previous = scalar
        }
        return result.capitalized
    }
}
