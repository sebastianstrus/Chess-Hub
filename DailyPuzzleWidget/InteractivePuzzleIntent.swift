import AppIntents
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
// Applies UCI moves to a FEN string and drives the interactive widget's
// tap state machine. Move validation is done by comparing against the
// puzzle's expected next move — the engine never generates legal moves,
// which keeps it small and dependency-free.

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

    /// Applies a UCI move to a FEN string, handling castling, en passant and
    /// promotion. Assumes the move is legal — callers vet legality upstream.
    static func apply(uci: String, to fen: String) -> String {
        guard uci.count >= 4 else { return fen }
        let from = String(uci.prefix(2))
        let to = String(uci.dropFirst(2).prefix(2))
        let promoChar: Character? = uci.count >= 5 ? uci.last : nil

        var pieces = parsePlacement(fen)
        guard let piece = pieces[from] else { return fen }
        pieces[from] = nil

        // Castling (king moves 2 files): also move the rook.
        if piece.lowercased() == "k",
           let fromFile = from.first, let toFile = to.first {
            let diff = abs(Int(toFile.asciiValue ?? 0) - Int(fromFile.asciiValue ?? 0))
            if diff == 2, let rank = from.last {
                let rookFrom: String
                let rookTo: String
                if toFile == "g" {
                    rookFrom = "h\(rank)"; rookTo = "f\(rank)"
                } else {
                    rookFrom = "a\(rank)"; rookTo = "d\(rank)"
                }
                if let rook = pieces[rookFrom] {
                    pieces[rookFrom] = nil
                    pieces[rookTo] = rook
                }
            }
        }

        // En passant capture: pawn moves diagonally into an empty square.
        if piece.lowercased() == "p",
           let fromFile = from.first, let toFile = to.first,
           fromFile != toFile, pieces[to] == nil,
           let fromRank = from.last {
            let capturedSquare = "\(toFile)\(fromRank)"
            pieces[capturedSquare] = nil
        }

        // Place piece (promoting if needed).
        if let promoChar {
            let promoted: Character = piece.isUppercase
                ? Character(String(promoChar).uppercased())
                : Character(String(promoChar).lowercased())
            pieces[to] = promoted
        } else {
            pieces[to] = piece
        }

        return serialize(placement: pieces, fromFEN: fen)
    }

    private static func serialize(placement: [String: Character], fromFEN fen: String) -> String {
        let files: [Character] = ["a","b","c","d","e","f","g","h"]
        var rows: [String] = []
        for rank in stride(from: 8, through: 1, by: -1) {
            var row = ""
            var empty = 0
            for fileIdx in 0..<8 {
                let sq = "\(files[fileIdx])\(rank)"
                if let p = placement[sq] {
                    if empty > 0 { row += "\(empty)"; empty = 0 }
                    row.append(p)
                } else {
                    empty += 1
                }
            }
            if empty > 0 { row += "\(empty)" }
            rows.append(row)
        }
        let placementStr = rows.joined(separator: "/")

        // Toggle side-to-move; leave the remaining fields as sensible defaults
        // since the widget doesn't rely on castling rights / halfmove counters.
        let parts = fen.split(separator: " ")
        let originalSide = parts.count > 1 ? String(parts[1]) : "w"
        let newSide = originalSide == "w" ? "b" : "w"
        return "\(placementStr) \(newSide) - - 0 1"
    }

    private static func pieceColor(_ ch: Character) -> Character {
        ch.isUppercase ? "w" : "b"
    }
}
