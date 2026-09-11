import SwiftUI
import ChessKit

struct WatchPuzzleSolverView: View {
    let initialPuzzle: Puzzle
    let theme: PuzzleTheme?

    @Environment(PuzzleStore.self) private var store
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var currentPuzzle: Puzzle
    @State private var board: Board = Board()
    @State private var selected: Square? = nil
    @State private var legalMoves: [Square] = []
    @State private var lastMove: (from: Square, to: Square)? = nil
    @State private var moveIndex: Int = 0
    @State private var state: SolveState = .playing
    @State private var didSetup = false

    enum SolveState { case playing, solved, failed }

    init(puzzle: Puzzle, theme: PuzzleTheme? = nil) {
        self.initialPuzzle = puzzle
        self.theme = theme
        self._currentPuzzle = State(initialValue: puzzle)
    }

    private var puzzle: Puzzle { currentPuzzle }
    private var isFav: Bool { store.isFavorite(puzzle.id) }

    var body: some View {
        VStack(spacing: 2) {
            headerRow
            WatchChessBoardView(
                board: board,
                flipped: !puzzle.playerIsWhite,
                selected: $selected,
                legalMoves: legalMoves,
                lastMove: lastMove,
                onSquareTap: handleTap
            )
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        .padding(.horizontal, 1)
        .onAppear(perform: setupIfNeeded)
    }

    @ViewBuilder
    private var headerRow: some View {
        HStack(spacing: 4) {
            switch state {
            case .playing:
                Text(puzzle.playerIsWhite ? "White" : "Black")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(DS.Colors.textPrimary)
                Spacer(minLength: 0)
                Button {
                    store.toggleFavorite(puzzle.id)
                } label: {
                    Image(systemName: isFav ? "heart.fill" : "heart")
                        .font(.system(size: 12))
                        .foregroundStyle(isFav ? DS.Colors.danger : DS.Colors.textSecondary)
                }
                .buttonStyle(.plain)
                Text("\(moveIndex / 2 + 1)/\((puzzle.playerMoves.count + 1) / 2)")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(DS.Colors.textSecondary)
            case .solved:
                Image(systemName: "checkmark.circle.fill").foregroundStyle(DS.Colors.success)
                Text("Solved").font(.system(size: 12, weight: .semibold)).foregroundStyle(DS.Colors.success)
                Spacer(minLength: 0)
                if let next = store.nextPuzzle(after: puzzle, in: theme) {
                    Button { loadNext(next) } label: {
                        Image(systemName: "arrow.right").font(.system(size: 12))
                    }
                    .buttonStyle(.plain)
                }
                Button(action: reset) {
                    Image(systemName: "arrow.counterclockwise").font(.system(size: 12))
                }
                .buttonStyle(.plain)
            case .failed:
                Image(systemName: "xmark.circle.fill").foregroundStyle(DS.Colors.danger)
                Text("Wrong").font(.system(size: 12, weight: .semibold)).foregroundStyle(DS.Colors.danger)
                Spacer(minLength: 0)
                Button(action: reset) {
                    Image(systemName: "arrow.counterclockwise").font(.system(size: 12))
                }
                .buttonStyle(.plain)
            }
        }
        .frame(height: 18)
        .padding(.horizontal, 6)
    }

    private func setupIfNeeded() {
        guard !didSetup else { return }
        didSetup = true
        reset()
    }

    private func reset() {
        guard let position = Position(fen: puzzle.fen) else { return }
        var b = Board(position: position)
        if let (from, to, promo) = parseUCI(puzzle.opponentFirstMove) {
            _ = performMove(on: &b, from: from, to: to, promotion: promo)
            lastMove = (from, to)
        } else {
            lastMove = nil
        }
        board = b
        selected = nil
        legalMoves = []
        moveIndex = 0
        state = .playing
    }

    private func loadNext(_ next: Puzzle) {
        currentPuzzle = next
        reset()
    }

    private func handleTap(_ square: Square) {
        guard state == .playing else { return }

        if let src = selected {
            if src == square {
                selected = nil
                legalMoves = []
                return
            }
            if legalMoves.contains(square) {
                attemptPlayerMove(from: src, to: square)
                return
            }
        }

        if let piece = board.position.piece(at: square), piece.color == board.position.sideToMove {
            selected = square
            legalMoves = board.legalMoves(forPieceAt: square)
            SoundManager.shared.playSelection()
        } else {
            selected = nil
            legalMoves = []
        }
    }

    private func attemptPlayerMove(from: Square, to: Square) {
        let expected = puzzle.playerMoves[moveIndex]
        guard let (eFrom, eTo, ePromo) = parseUCI(expected) else { return }

        let matches = (from == eFrom && to == eTo)
        store.recordMoveAttempt(correct: matches)

        if matches {
            let wasCapture = board.position.piece(at: to) != nil
            _ = performMove(on: &board, from: from, to: to, promotion: ePromo)
            lastMove = (from, to)
            selected = nil
            legalMoves = []
            moveIndex += 1
            SoundManager.shared.playMove(isCapture: wasCapture)

            if moveIndex >= puzzle.playerMoves.count {
                state = .solved
                store.markSolved(puzzle.id)
                SoundManager.shared.playSuccess()
                if appState.autoAdvanceEnabled, let next = store.nextPuzzle(after: puzzle, in: theme) {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                        guard state == .solved else { return }
                        loadNext(next)
                    }
                }
                return
            }

            let opponentUCI = puzzle.playerMoves[moveIndex]
            if let (oFrom, oTo, oPromo) = parseUCI(opponentUCI) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    let wasCap = board.position.piece(at: oTo) != nil
                    _ = performMove(on: &board, from: oFrom, to: oTo, promotion: oPromo)
                    lastMove = (oFrom, oTo)
                    moveIndex += 1
                    SoundManager.shared.playMove(isCapture: wasCap)
                    if moveIndex >= puzzle.playerMoves.count {
                        state = .solved
                        store.markSolved(puzzle.id)
                        SoundManager.shared.playSuccess()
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

    private func performMove(on board: inout Board, from: Square, to: Square, promotion: Piece.Kind?) -> Move? {
        guard let move = board.move(pieceAt: from, to: to) else { return nil }
        if let promotion, move.promotedPiece != nil {
            return board.completePromotion(of: move, to: promotion)
        }
        return move
    }

    private func parseUCI(_ uci: String) -> (Square, Square, Piece.Kind?)? {
        guard uci.count == 4 || uci.count == 5 else { return nil }
        let fromStr = String(uci.prefix(2))
        let toStr = String(uci.dropFirst(2).prefix(2))
        let from = Square(fromStr)
        let to = Square(toStr)
        var promo: Piece.Kind? = nil
        if uci.count == 5 {
            switch uci.last {
            case "q": promo = .queen
            case "r": promo = .rook
            case "b": promo = .bishop
            case "n": promo = .knight
            default:  promo = nil
            }
        }
        return (from, to, promo)
    }
}
