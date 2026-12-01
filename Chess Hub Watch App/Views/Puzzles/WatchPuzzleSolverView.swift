import SwiftUI
import ChessKit

struct WatchPuzzleSolverView: View {
    let initialPuzzle: Puzzle
    let theme: PuzzleTheme?

    @Environment(PuzzleStore.self) private var store
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var currentPuzzle: Puzzle
    @State private var boardState: WatchChessBoardState
    @State private var selected: Square? = nil
    @State private var legalMoves: [Square] = []
    @State private var moveIndex: Int = 0
    @State private var state: SolveState = .playing
    @State private var didSetup = false
    @State private var opponentMoved = false
    @State private var pendingPromotion: PendingPromotion? = nil

    enum SolveState { case playing, solved, failed }

    private struct PendingPromotion: Equatable {
        let from: Square
        let to: Square
    }

    init(puzzle: Puzzle, theme: PuzzleTheme? = nil) {
        self.initialPuzzle = puzzle
        self.theme = theme
        self._currentPuzzle = State(initialValue: puzzle)
        self._boardState    = State(initialValue: WatchChessBoardState(fen: puzzle.fen))
    }

    private var puzzle: Puzzle { currentPuzzle }
    private var isFav: Bool { store.isFavorite(puzzle.id) }

    var body: some View {
        // Measured before `.ignoresSafeArea` below discards it, so this is the
        // real per-device status-bar/clock band height rather than a constant
        // tuned for one screen size (which drifted on larger watches).
        GeometryReader { outerGeo in
            let statusBarHeight = outerGeo.safeAreaInsets.top
            // The row's own text/icons only fill a portion of the status-bar
            // band — the rest is empty inset below them. Lifting the board up
            // into that unused slice (bounded well clear of the row's visible
            // content) brings it closer to the header on any watch size.
            let boardLift = statusBarHeight * 0.2

            VStack(spacing: 0) {
                headerRow
                    .frame(height: statusBarHeight, alignment: .center)
                    // The system clock's vertical center isn't a fixed distance
                    // from the band's midpoint or its bottom edge — pixel-measured
                    // on 40mm/46mm/49mm simulators, clock center vs. band height
                    // fits a line (clockCenter ≈ 0.869 * band - 13.23) much more
                    // closely than either a flat offset or a bottom-anchored one,
                    // both of which drifted a couple points on the 40mm band.
                    .offset(y: 0.369 * statusBarHeight - 13.23)

                GeometryReader { geo in
                    let size = min(geo.size.width, geo.size.height) * 0.92
                    ZStack {
                        WatchChessBoardView(
                            state: boardState,
                            flipped: !puzzle.playerIsWhite,
                            selected: $selected,
                            legalMoves: legalMoves,
                            onSquareTap: handleTap
                        )
                        .frame(width: size, height: size)

                        if pendingPromotion != nil {
                            promotionPicker(size: size)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                }
                .offset(y: -boardLift)
            }
            .ignoresSafeArea(edges: [.horizontal, .top, .bottom])
        }
        .navigationBarBackButtonHidden(true)
        .gesture(edgeSwipeBackGesture)
        .onAppear(perform: setupIfNeeded)
    }

    // The system back button is hidden (it overlapped the board), which also
    // disables watchOS's built-in edge-swipe-to-dismiss — hiding the button
    // and the swipe gesture are coupled on this platform. This reimplements
    // just the swipe: a rightward drag starting near the leading edge pops
    // the view, same gesture people expect from the hidden back button.
    private var edgeSwipeBackGesture: some Gesture {
        DragGesture(minimumDistance: 20)
            .onEnded { value in
                guard value.startLocation.x < 24,
                      value.translation.width > 50,
                      abs(value.translation.height) < value.translation.width else { return }
                dismiss()
            }
    }

    // MARK: - Header

    // Icon in place of a text label ("White"/"Black"/"Solved!"/"Wrong") —
    // those strings wrap to two lines in some locales and crowd the header.
    @ViewBuilder
    private var statusIcon: some View {
        switch state {
        case .playing:
            Circle()
                .fill(puzzle.playerIsWhite ? Color.white : Color.black)
                .overlay(Circle().stroke(Color.white.opacity(0.5), lineWidth: 1))
                .frame(width: 14, height: 14)
                .accessibilityLabel(puzzle.playerIsWhite ? L("White") : L("Black"))
        case .solved:
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(DS.Colors.success)
                .accessibilityLabel(L("Solved!"))
        case .failed:
            Image(systemName: "xmark.circle.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(DS.Colors.danger)
                .accessibilityLabel(L("Wrong"))
        }
    }

    // Custom top row that sits in the same visual band as the system clock.
    // The trailing inset leaves room for that chrome (which the system draws
    // on top). We can't use .toolbar on this pushed watchOS view — it
    // triggers a PUICStackedNavigationBar assertion.
    private var headerRow: some View {
        HStack(alignment: .center, spacing: 4) {
            statusIcon
            Spacer(minLength: 0)
            controlsOverlay
        }
        .padding(.leading, 16)
        .padding(.trailing, 66)
        // The system clock always sits at the physical top-right, so keep
        // this row left-to-right in RTL languages too: the turn indicator
        // stays on the left and the trailing inset keeps clear of the clock.
        .environment(\.layoutDirection, .leftToRight)
    }

    @ViewBuilder
    private var controlsOverlay: some View {
        switch state {
        case .playing:
            HStack(spacing: 8) {
                Text("\(moveIndex / 2 + 1)/\((puzzle.playerMoves.count + 1) / 2)")
                    .font(.system(size: 15, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white)

                Button {
                    store.toggleFavorite(puzzle.id)
                } label: {
                    Image(systemName: isFav ? "heart.fill" : "heart")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(isFav ? DS.Colors.danger : .white)
                        .frame(width: 16, height: 16)
                }
                .buttonStyle(.plain)
            }
        case .solved:
            HStack(spacing: 4) {
                if let next = store.nextPuzzle(after: puzzle, in: theme) {
                    Button { loadNext(next) } label: {
                        Image(systemName: "arrow.forward")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(DS.Colors.success)
                            .frame(width: 16, height: 16)
                    }
                    .buttonStyle(.plain)
                }
                Button(action: reset) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(DS.Colors.success)
                        .frame(width: 16, height: 16)
                }
                .buttonStyle(.plain)
            }
        case .failed:
            Button(action: reset) {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(DS.Colors.danger)
                    .frame(width: 16, height: 16)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Promotion picker

    private static let promotionKinds: [Piece.Kind] = [.queen, .knight, .rook, .bishop]

    @ViewBuilder
    private func promotionPicker(size: CGFloat) -> some View {
        Color.black.opacity(0.65)
            .frame(width: size, height: size)
            .contentShape(Rectangle())
            .onTapGesture { pendingPromotion = nil }

        let playerColor: Piece.Color = puzzle.playerIsWhite ? .white : .black
        let sqSize = size / 4
        VStack(spacing: 0) {
            ForEach(0..<Self.promotionKinds.count, id: \.self) { i in
                let kind = Self.promotionKinds[i]
                let piece = Piece(kind, color: playerColor, square: .a1)
                Button {
                    let pending = pendingPromotion
                    pendingPromotion = nil
                    if let p = pending {
                        performPlayerMove(from: p.from, to: p.to, promotion: kind)
                    }
                } label: {
                    ZStack {
                        Circle().fill(Color.white)
                        Image(pieceImageName(piece))
                            .resizable()
                            .scaledToFit()
                            .padding(sqSize * 0.10)
                    }
                    .frame(width: sqSize * 0.85, height: sqSize * 0.85)
                }
                .buttonStyle(.plain)
                .frame(width: sqSize, height: sqSize)
            }
        }
        .frame(width: size, height: size)
    }

    private func pieceImageName(_ piece: Piece) -> String {
        let color = piece.color == .white ? "w" : "b"
        let kind: String
        switch piece.kind {
        case .king:   kind = "K"
        case .queen:  kind = "Q"
        case .rook:   kind = "R"
        case .bishop: kind = "B"
        case .knight: kind = "N"
        case .pawn:   kind = "P"
        }
        return appState.pieceSet.assetName(colorChar: color, typeChar: kind)
    }

    // MARK: - Setup / reset

    private func setupIfNeeded() {
        guard !didSetup else { return }
        didSetup = true
        reset()
    }

    private func reset() {
        boardState.reset(fen: puzzle.fen)
        selected = nil
        legalMoves = []
        moveIndex = 0
        state = .playing
        opponentMoved = false
        pendingPromotion = nil

        // Play opponent's first move with a short delay so the animation
        // is visible after the board appears.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            guard moveIndex == 0, state == .playing else { return }
            if let (from, to, promo) = boardState.parseUCI(puzzle.opponentFirstMove) {
                boardState.move(from: from, to: to, promotion: promo, animated: true)
            }
            opponentMoved = true
        }
    }

    private func loadNext(_ next: Puzzle) {
        currentPuzzle = next
        reset()
    }

    // MARK: - Tap handling

    private func handleTap(_ square: Square) {
        guard state == .playing, opponentMoved, pendingPromotion == nil else { return }

        if let src = selected {
            if src == square {
                selected = nil
                legalMoves = []
                return
            }
            if legalMoves.contains(square) {
                // Promotion needs the picker.
                if boardState.isPromotionMove(from: src, to: square) {
                    selected = nil
                    legalMoves = []
                    withAnimation(.easeInOut(duration: 0.2)) {
                        pendingPromotion = PendingPromotion(from: src, to: square)
                    }
                    return
                }
                performPlayerMove(from: src, to: square, promotion: nil)
                return
            }
        }

        if let piece = boardState.piece(at: square), piece.color == boardState.board.position.sideToMove {
            selected = square
            legalMoves = boardState.legalSquares(from: square)
            SoundManager.shared.playSelection()
        } else {
            selected = nil
            legalMoves = []
        }
    }

    // MARK: - Move execution

    private func performPlayerMove(from: Square, to: Square, promotion: Piece.Kind?) {
        let expected = puzzle.playerMoves[moveIndex]
        guard let (eFrom, eTo, ePromo) = boardState.parseUCI(expected) else { return }

        let matchesExpected = (from == eFrom && to == eTo && promotion == ePromo)
        // Accept any legal checkmating move on the final ply of a mate puzzle,
        // since some Lichess mate puzzles have multiple mating moves ("cooks")
        // but only record one line. Mirrors `LiveChessBoardView`'s behavior.
        let isAlternateMate = !matchesExpected
            && moveIndex == puzzle.playerMoves.count - 1
            && puzzle.themes.contains("mate")
            && moveDeliversCheckmate(from: from, to: to, promotion: promotion)

        let matches = matchesExpected || isAlternateMate
        store.recordMoveAttempt(correct: matches)

        if matches {
            boardState.move(from: from, to: to, promotion: promotion, animated: true)
            selected = nil
            legalMoves = []
            moveIndex += 1

            if moveIndex >= puzzle.playerMoves.count {
                state = .solved
                store.markSolved(puzzle.id)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    SoundManager.shared.playSuccess()
                }
                if appState.autoAdvanceEnabled, let next = store.nextPuzzle(after: puzzle, in: theme) {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                        guard state == .solved else { return }
                        loadNext(next)
                    }
                }
                return
            }

            // Opponent reply
            let opponentUCI = puzzle.playerMoves[moveIndex]
            if let (oFrom, oTo, oPromo) = boardState.parseUCI(opponentUCI) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                    boardState.move(from: oFrom, to: oTo, promotion: oPromo, animated: true)
                    moveIndex += 1
                    if moveIndex >= puzzle.playerMoves.count {
                        state = .solved
                        store.markSolved(puzzle.id)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                            SoundManager.shared.playSuccess()
                        }
                    }
                }
            }
        } else {
            state = .failed
            selected = nil
            legalMoves = []
            SoundManager.shared.playFailure()
        }
    }

    private func moveDeliversCheckmate(from: Square, to: Square, promotion: Piece.Kind? = nil) -> Bool {
        var scratch = boardState.board
        guard let move = scratch.move(pieceAt: from, to: to) else { return false }
        if let promotion, case .promotion = scratch.state {
            scratch.completePromotion(of: move, to: promotion)
        }
        if case .checkmate = scratch.state { return true }
        return false
    }
}
