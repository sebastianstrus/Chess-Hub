import AppIntents
import ChessKit
import Foundation
import WidgetKit

// MARK: - Tap Square Intent
//
// Fired when the user taps a square inside the interactive daily puzzle
// widget. Runs in the widget extension process (no `openAppWhenRun`) and
// mutates the shared `WidgetPuzzleProgress` state that the widget view
// reads on its next timeline refresh.

struct TapSquareIntent: AppIntent {
    static var title: LocalizedStringResource = "Tap Chess Square"
    static var description = IntentDescription("Handles taps on the interactive chess widget.")

    @Parameter(title: "Square")
    var square: String

    init() {}
    init(square: String) { self.square = square }

    func perform() async throws -> some IntentResult {
        WidgetPuzzleEngine.handleTap(on: square)
        return .result()
    }
}

// MARK: - Puzzle Engine
//
// Drives the interactive widget's tap state machine and defers all chess
// rules (legal moves, castling, en passant, promotion, check) to ChessKit
// so the widget matches the app's `LiveChessBoardView` behavior exactly.

enum WidgetPuzzleEngine {

    /// Load current progress, or seed a fresh one from the daily snapshot
    /// by applying the opponent's setup move so the player is on move.
    static func loadOrInitProgress() -> (WidgetPuzzleProgress, DailyPuzzleSnapshot)? {
        guard let snapshot = SharedStorage.readDailyPuzzle(),
              let moves = snapshot.moves,
              !moves.isEmpty else { return nil }

        if let existing = SharedStorage.readWidgetPuzzleProgress(),
           existing.puzzleId == snapshot.id {
            return (existing, snapshot)
        }

        // Seed fresh state: apply opponent's first (setup) move so it's the
        // player's turn from the very first frame the widget shows.
        let setup = moves[0]
        let fenAfterSetup = apply(uci: setup, to: snapshot.fen)
        let progress = WidgetPuzzleProgress(
            puzzleId: snapshot.id,
            currentFEN: fenAfterSetup,
            solutionIndex: 0,
            selectedSquare: nil,
            lastMoveFrom: String(setup.prefix(2)),
            lastMoveTo: String(setup.dropFirst(2).prefix(2)),
            solved: SharedStorage.isDailySolvedToday()
        )
        SharedStorage.writeWidgetPuzzleProgress(progress)
        return (progress, snapshot)
    }

    static func handleTap(on square: String) {
        guard let (initial, snapshot) = loadOrInitProgress(),
              let allMoves = snapshot.moves else { return }
        var progress = initial
        if progress.solved { return }

        let playerMoves = Array(allMoves.dropFirst())
        let playerColorChar: Character = snapshot.playerIsWhite ? "w" : "b"
        let board = parsePlacement(progress.currentFEN)
        let pieceAtSquare = board[square]

        // Case 1: no selection yet — try to select a player piece.
        guard let selected = progress.selectedSquare else {
            if let piece = pieceAtSquare, pieceColor(piece) == playerColorChar {
                progress.selectedSquare = square
                SharedStorage.writeWidgetPuzzleProgress(progress)
            }
            return
        }

        // Case 2: tapping the currently-selected square deselects it.
        if selected == square {
            progress.selectedSquare = nil
            SharedStorage.writeWidgetPuzzleProgress(progress)
            return
        }

        // Case 3: tapping another own piece changes the selection.
        if let piece = pieceAtSquare, pieceColor(piece) == playerColorChar {
            progress.selectedSquare = square
            SharedStorage.writeWidgetPuzzleProgress(progress)
            return
        }

        // Case 4: attempt a move from `selected` to `square`.
        guard progress.solutionIndex < playerMoves.count else { return }
        let expected = playerMoves[progress.solutionIndex]
        let expectedFrom = String(expected.prefix(2))
        let expectedTo = String(expected.dropFirst(2).prefix(2))
        let expectedPromo: Character? = expected.count >= 5 ? expected.last : nil

        if selected == expectedFrom && square == expectedTo {
            let uciToApply: String
            if let promo = expectedPromo {
                uciToApply = "\(selected)\(square)\(promo)"
            } else {
                uciToApply = "\(selected)\(square)"
            }
            progress.currentFEN = apply(uci: uciToApply, to: progress.currentFEN)
            progress.lastMoveFrom = selected
            progress.lastMoveTo = square
            progress.selectedSquare = nil
            progress.solutionIndex += 1

            // If the puzzle isn't finished, apply the opponent's response.
            if progress.solutionIndex < playerMoves.count {
                let oppUCI = playerMoves[progress.solutionIndex]
                progress.currentFEN = apply(uci: oppUCI, to: progress.currentFEN)
                progress.lastMoveFrom = String(oppUCI.prefix(2))
                progress.lastMoveTo = String(oppUCI.dropFirst(2).prefix(2))
                progress.solutionIndex += 1
            }

            if progress.solutionIndex >= playerMoves.count {
                progress.solved = true
                SharedStorage.writeDailySolvedDate(Date())
            }

            SharedStorage.writeWidgetPuzzleProgress(progress)
            return
        }

        // Wrong destination — just clear selection. No red flash in widgets
        // because they can't animate; a stale flash would just look broken.
        progress.selectedSquare = nil
        SharedStorage.writeWidgetPuzzleProgress(progress)
    }

    // MARK: FEN parsing

    /// Returns a map of algebraic square → FEN piece char (uppercase = white).
    static func parsePlacement(_ fen: String) -> [String: Character] {
        var pieces: [String: Character] = [:]
        guard let placement = fen.split(separator: " ").first else { return pieces }
        let files: [Character] = ["a","b","c","d","e","f","g","h"]
        let ranks = placement.split(separator: "/")
        for (rowIdx, row) in ranks.enumerated() {
            let rankNumber = 8 - rowIdx
            var fileIdx = 0
            for ch in row {
                if let digit = ch.wholeNumberValue {
                    fileIdx += digit
                } else if fileIdx < 8 {
                    let sq = "\(files[fileIdx])\(rankNumber)"
                    pieces[sq] = ch
                    fileIdx += 1
                }
            }
        }
        return pieces
    }

    /// Applies a UCI move to a FEN string using ChessKit so castling rights
    /// and en passant target squares are preserved in the resulting FEN.
    static func apply(uci: String, to fen: String) -> String {
        guard uci.count >= 4,
              let position = Position(fen: fen) else { return fen }

        let fromStr = String(uci.prefix(2))
        let toStr = String(uci.dropFirst(2).prefix(2))
        let promoChar: Character? = uci.count >= 5 ? uci.last : nil

        var board = Board(position: position)
        let from = Square(fromStr)
        let to = Square(toStr)
        guard let move = board.move(pieceAt: from, to: to) else { return fen }

        if let promoChar, let kind = promotionKind(from: promoChar),
           case .promotion = board.state {
            board.completePromotion(of: move, to: kind)
        }
        return board.position.fen
    }

    // MARK: Legal moves & check detection

    /// Legal destination squares (algebraic) for the piece at `square`,
    /// computed with full chess rules (castling, en passant, pinned pieces).
    static func legalDestinations(from square: String, in fen: String) -> [String] {
        guard let position = Position(fen: fen) else { return [] }
        let board = Board(position: position)
        let from = Square(square)
        return board.legalMoves(forPieceAt: from).map(\.notation)
    }

    /// The square of the king currently in check (or checkmate), or nil
    /// if no king is in check.
    static func kingInCheckSquare(in fen: String) -> String? {
        guard let position = Position(fen: fen) else { return nil }
        let board = Board(position: position)
        let color: Piece.Color
        switch board.state {
        case .check(let c): color = c
        case .checkmate(let c): color = c
        default: return nil
        }
        return board.position.pieces
            .first { $0.kind == .king && $0.color == color }?
            .square.notation
    }

    private static func promotionKind(from char: Character) -> Piece.Kind? {
        switch Character(String(char).lowercased()) {
        case "q": return .queen
        case "r": return .rook
        case "b": return .bishop
        case "n": return .knight
        default:  return nil
        }
    }

    private static func pieceColor(_ ch: Character) -> Character {
        ch.isUppercase ? "w" : "b"
    }
}
