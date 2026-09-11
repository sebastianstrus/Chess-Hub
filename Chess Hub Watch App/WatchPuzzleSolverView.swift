import SwiftUI
import ChessKit

struct WatchPuzzleSolverView: View {
    let puzzle: Puzzle

    @State private var board: Board = Board()
    @State private var selected: Square? = nil
    @State private var legalMoves: [Square] = []
    @State private var lastMove: (from: Square, to: Square)? = nil
    @State private var moveIndex: Int = 0
    @State private var state: SolveState = .playing
    @State private var didSetup = false

    enum SolveState {
        case playing, solved, failed
    }

    var body: some View {
        VStack(spacing: 4) {
            WatchChessBoardView(
                board: board,
                flipped: !puzzle.playerIsWhite,
                selected: $selected,
                legalMoves: legalMoves,
                lastMove: lastMove,
                onSquareTap: handleTap
            )

            statusRow
                .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 2)
        .navigationTitle(navTitle)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: setupIfNeeded)
    }

    private var navTitle: String {
        switch state {
        case .playing: return puzzle.playerIsWhite ? "White to move" : "Black to move"
        case .solved:  return "Solved"
        case .failed:  return "Try again"
        }
    }

    @ViewBuilder
    private var statusRow: some View {
        switch state {
        case .playing:
            HStack(spacing: 6) {
                Text("#\(puzzle.id)")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(moveIndex / 2 + 1) / \((puzzle.playerMoves.count + 1) / 2)")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
        case .solved:
            HStack(spacing: 6) {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                Text("Solved").font(.system(size: 13, weight: .semibold))
                Spacer()
                Button(action: reset) {
                    Image(systemName: "arrow.counterclockwise")
                }
                .buttonStyle(.plain)
            }
        case .failed:
            HStack(spacing: 6) {
                Image(systemName: "xmark.circle.fill").foregroundStyle(.red)
                Text("Wrong").font(.system(size: 13, weight: .semibold))
                Spacer()
                Button(action: reset) {
                    Image(systemName: "arrow.counterclockwise")
                }
                .buttonStyle(.plain)
            }
        }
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
        } else {
            selected = nil
            legalMoves = []
        }
    }

    private func attemptPlayerMove(from: Square, to: Square) {
        let expected = puzzle.playerMoves[moveIndex]
        guard let (eFrom, eTo, ePromo) = parseUCI(expected) else { return }

        let matches = (from == eFrom && to == eTo)

        if matches {
            _ = performMove(on: &board, from: from, to: to, promotion: ePromo)
            lastMove = (from, to)
            selected = nil
            legalMoves = []
            moveIndex += 1

            if moveIndex >= puzzle.playerMoves.count {
                state = .solved
                return
            }

            let opponentUCI = puzzle.playerMoves[moveIndex]
            if let (oFrom, oTo, oPromo) = parseUCI(opponentUCI) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    _ = performMove(on: &board, from: oFrom, to: oTo, promotion: oPromo)
                    lastMove = (oFrom, oTo)
                    moveIndex += 1
                    if moveIndex >= puzzle.playerMoves.count {
                        state = .solved
                    }
                }
            }
        } else {
            state = .failed
            selected = nil
            legalMoves = []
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
