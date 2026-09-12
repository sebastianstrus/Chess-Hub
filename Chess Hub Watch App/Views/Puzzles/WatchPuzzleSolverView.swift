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
        GeometryReader { geo in
            let size = min(geo.size.width, geo.size.height)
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
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
        .navigationTitle(statusTitle)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                trailingToolbarContent
            }
        }
        .onAppear(perform: setupIfNeeded)
    }

    // MARK: - Toolbar / title

    private var statusTitle: String {
        switch state {
        case .playing: return puzzle.playerIsWhite ? "White" : "Black"
        case .solved:  return "Solved!"
        case .failed:  return "Wrong"
        }
    }

    @ViewBuilder
    private var trailingToolbarContent: some View {
        switch state {
        case .playing:
            HStack(spacing: 6) {
                Button {
                    store.toggleFavorite(puzzle.id)
                } label: {
                    Image(systemName: isFav ? "heart.fill" : "heart")
                        .foregroundStyle(isFav ? DS.Colors.danger : DS.Colors.textSecondary)
                }
                .buttonStyle(.plain)

                Text("\(moveIndex / 2 + 1)/\((puzzle.playerMoves.count + 1) / 2)")
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .foregroundStyle(DS.Colors.textSecondary)
            }
        case .solved:
            HStack(spacing: 6) {
                if let next = store.nextPuzzle(after: puzzle, in: theme) {
                    Button { loadNext(next) } label: {
                        Image(systemName: "arrow.right").foregroundStyle(DS.Colors.success)
                    }
                    .buttonStyle(.plain)
                }
                Button(action: reset) {
                    Image(systemName: "arrow.counterclockwise").foregroundStyle(DS.Colors.success)
                }
                .buttonStyle(.plain)
            }
        case .failed:
            Button(action: reset) {
                Image(systemName: "arrow.counterclockwise").foregroundStyle(DS.Colors.danger)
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

        let matches = (from == eFrom && to == eTo && promotion == ePromo)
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
}
