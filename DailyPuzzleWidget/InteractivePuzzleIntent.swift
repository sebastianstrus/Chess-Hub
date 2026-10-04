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
        let outcome = WidgetPuzzleEngine.handleTap(on: square)
        await WidgetPuzzleEngine.sequence(outcome)
        return .result()
    }
}

// MARK: - Promote Intent
//
// Fired when the user picks a piece from the promotion picker overlay. The
// `kind` parameter is a single-character UCI-style promotion code (q/n/r/b).

struct PromoteIntent: AppIntent {
    static var title: LocalizedStringResource = "Promote Pawn"
    static var description = IntentDescription("Completes a pawn promotion with the chosen piece.")

    @Parameter(title: "Kind")
    var kind: String

    init() {}
    init(kind: String) { self.kind = kind }

    func perform() async throws -> some IntentResult {
        let outcome = WidgetPuzzleEngine.completePromotion(kind: kind)
        await WidgetPuzzleEngine.sequence(outcome)
        return .result()
    }
}

// MARK: - Cancel Promotion Intent
//
// Fired when the user taps the dimmed area outside the promotion picker.

struct CancelPromotionIntent: AppIntent {
    static var title: LocalizedStringResource = "Cancel Promotion"

    init() {}

    func perform() async throws -> some IntentResult {
        WidgetPuzzleEngine.cancelPromotion()
        return .result()
    }
}

// MARK: - Reset Daily Puzzle Intent
//
// Fired by the again-button shown in the interactive widgets. Wipes the
// in-progress board state and the "solved today" flag so the daily puzzle
// can be played again from scratch, and records a reset signal the main
// app picks up so its own solved state (puzzle library, stats) stays in
// sync with the widget.

struct ResetDailyPuzzleIntent: AppIntent {
    static var title: LocalizedStringResource = "Solve Again"
    static var description = IntentDescription("Resets today's daily puzzle so it can be solved again.")

    init() {}

    func perform() async throws -> some IntentResult {
        WidgetPuzzleEngine.resetDailyPuzzle()
        return .result()
    }
}

// MARK: - Puzzle Engine
//
// Drives the interactive widget's tap state machine and defers all chess
// rules (legal moves, castling, en passant, promotion, check) to ChessKit
// so the widget matches the app's `LiveChessBoardView` behavior exactly.

enum WidgetPuzzleEngine {

    /// Describes what a state-mutating call did, so the calling intent knows
    /// how to pace the rest of `perform()`.
    struct MoveOutcome {
        var pendingMoveSound: (isCapture: Bool, isCastle: Bool)? = nil
        var justSolved = false
    }

    /// Fires a `MoveOutcome`'s move sound and, if nothing solved yet, applies
    /// the opponent's queued response and fires its sound too — then plays
    /// the success chime if either move just solved the puzzle.
    ///
    /// Move sounds play immediately, synchronously, from inside this still-
    /// running `perform()` call. Several approaches to defer them closer to
    /// the move's on-screen animation were tried and rejected, each
    /// confirmed by on-device testing to make things worse, not better:
    ///   - `DispatchQueue.asyncAfter` after `perform()` returns: the widget
    ///     extension process gets suspended almost immediately on return, so
    ///     the deferred sound doesn't play late — it sits frozen until some
    ///     *unrelated* future tap wakes the process, firing at the wrong
    ///     moment entirely.
    ///   - `await Task.sleep` before playing (but still before returning):
    ///     the animation can't start until `perform()` returns, so delaying
    ///     before return pushes the animation back by the same amount —
    ///     the sound-to-animation gap never actually shrinks, only overall
    ///     latency grows.
    ///   - Explicitly calling `WidgetCenter.reloadTimelines` before sleeping,
    ///     hoping the reload/render would run concurrently with the sleep:
    ///     in practice this just added the sleep's latency on top without
    ///     closing the gap either.
    /// Reliable sound delivery and sound-after-animation timing are
    /// mutually exclusive in this architecture — playing immediately is the
    /// best available trade-off. The success chime still uses `await
    /// Task.sleep`, which trails the move sound by a short buffer — but
    /// unlike the move sound, this sleep runs *before* `perform()` returns,
    /// so it also pushes back the start of the move's on-screen animation
    /// (the widget only re-renders once `perform()` returns). Kept short so
    /// the chime doesn't cut off the move sound without noticeably delaying
    /// the animation.
    static func sequence(_ outcome: MoveOutcome) async {
        if let sound = outcome.pendingMoveSound {
            WidgetSoundPlayer.playMove(isCapture: sound.isCapture, isCastle: sound.isCastle)
        }

        if outcome.justSolved {
            try? await Task.sleep(nanoseconds: 120_000_000)
            WidgetSoundPlayer.playSuccess()
            return
        }

        let followup = applyOpponentResponseIfNeeded()
        if let sound = followup.pendingMoveSound {
            // `delayed: true` plays a variant with silence baked into the
            // start of the file instead of an `await Task.sleep` gap here —
            // separates it from the user's own move sound without adding
            // any latency to `perform()`'s return.
            WidgetSoundPlayer.playMove(isCapture: sound.isCapture, isCastle: sound.isCastle, delayed: true)
        }
        if followup.justSolved {
            try? await Task.sleep(nanoseconds: 120_000_000)
            WidgetSoundPlayer.playSuccess()
        }
    }

    /// Load current progress, or seed a fresh one from the daily snapshot
    /// by applying the opponent's setup move so the player is on move.
    ///
    /// The freshly-seeded progress carries `intermediate*` fields describing
    /// the pre-setup-move position, so the timeline provider's existing
    /// two-entry animation sequence (see `DailyPuzzleWidget.intermediateEntry`)
    /// plays that leading move the same way `LiveChessBoardView.setupPuzzle()`
    /// animates it in the main app — including every time the board is reset,
    /// since a reset wipes progress back to nil and re-seeds it here.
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
        let (preIDs, preNext) = seedPieceIDs(from: snapshot.fen)
        let fenAfterSetup = apply(uci: setup, to: snapshot.fen)
        var ids = preIDs
        var next = preNext
        updatePieceIDs(&ids, nextID: &next, from: snapshot.fen, to: fenAfterSetup)

        var progress = WidgetPuzzleProgress(
            puzzleId: snapshot.id,
            currentFEN: fenAfterSetup,
            solutionIndex: 0,
            selectedSquare: nil,
            lastMoveFrom: String(setup.prefix(2)),
            lastMoveTo: String(setup.dropFirst(2).prefix(2)),
            solved: SharedStorage.isDailySolvedToday(),
            pieceIDBySquare: ids,
            nextPieceID: next
        )
        progress.intermediateFEN = snapshot.fen
        progress.intermediatePieceIDBySquare = preIDs
        progress.intermediateLastMoveFrom = nil
        progress.intermediateLastMoveTo = nil
        progress.intermediateExpiresAt = Date().addingTimeInterval(0.6)

        SharedStorage.writeWidgetPuzzleProgress(progress)
        return (progress, snapshot)
    }

    /// Clears the intermediate-animation snapshot. Called before applying
    /// any new user move so a stale snapshot from a previous move doesn't
    /// cause the provider to emit an unrelated two-entry sequence.
    private static func clearIntermediate(_ progress: inout WidgetPuzzleProgress) {
        progress.intermediateFEN = nil
        progress.intermediatePieceIDBySquare = nil
        progress.intermediateLastMoveFrom = nil
        progress.intermediateLastMoveTo = nil
        progress.intermediateExpiresAt = nil
    }

    /// Applies a move to `progress`, keeping both `currentFEN` and the
    /// stable piece-identity map in sync so the widget can animate the
    /// resulting position transition.
    private static func applyAndTrack(
        uci: String,
        into progress: inout WidgetPuzzleProgress
    ) {
        let before = progress.currentFEN
        let after = apply(uci: uci, to: before)
        progress.currentFEN = after
        if progress.pieceIDBySquare.isEmpty {
            // Backfill for older stored progress that predates ID tracking.
            let (ids, next) = seedPieceIDs(from: before)
            progress.pieceIDBySquare = ids
            progress.nextPieceID = next
        }
        updatePieceIDs(&progress.pieceIDBySquare,
                       nextID: &progress.nextPieceID,
                       from: before,
                       to: after)
    }

    /// Handles a square tap. Applies at most the user's move; the caller
    /// (`sequence`) handles pacing any follow-up opponent response or
    /// success chime.
    @discardableResult
    static func handleTap(on square: String) -> MoveOutcome {
        guard let (initial, snapshot) = loadOrInitProgress(),
              let allMoves = snapshot.moves else { return MoveOutcome() }
        var progress = initial
        if progress.solved { return MoveOutcome() }

        // If a promotion picker is already up, treat any square tap as a
        // cancel — mirrors the "tap outside picker cancels" behavior in
        // `LiveChessBoardView`.
        if progress.pendingPromotionFrom != nil {
            progress.pendingPromotionFrom = nil
            progress.pendingPromotionTo = nil
            progress.selectedSquare = nil
            SharedStorage.writeWidgetPuzzleProgress(progress)
            return MoveOutcome()
        }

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
            return MoveOutcome()
        }

        // Case 2: tapping the currently-selected square deselects it.
        if selected == square {
            progress.selectedSquare = nil
            SharedStorage.writeWidgetPuzzleProgress(progress)
            return MoveOutcome()
        }

        // Case 3: tapping another own piece changes the selection.
        if let piece = pieceAtSquare, pieceColor(piece) == playerColorChar {
            progress.selectedSquare = square
            SharedStorage.writeWidgetPuzzleProgress(progress)
            return MoveOutcome()
        }

        // Case 4: attempt a move from `selected` to `square`.
        guard progress.solutionIndex < playerMoves.count else { return MoveOutcome() }
        let expected = playerMoves[progress.solutionIndex]
        let expectedFrom = String(expected.prefix(2))
        let expectedTo = String(expected.dropFirst(2).prefix(2))

        let matchesExpected = (selected == expectedFrom && square == expectedTo)
        // Accept any legal checkmating move on the final ply of a mate puzzle,
        // since some Lichess mate puzzles have multiple mating moves ("cooks")
        // but only record one line. Mirrors `LiveChessBoardView`'s behavior.
        let isAlternateMate = !matchesExpected
            && progress.solutionIndex == playerMoves.count - 1
            && snapshot.themes?.contains("mate") == true
            && moveDeliversCheckmate(from: selected, to: square, in: progress.currentFEN)

        if matchesExpected || isAlternateMate {
            // Promotion move — show the picker instead of auto-completing.
            // The actual move is deferred to `completePromotion(kind:)`.
            if isPromotionMove(from: selected, to: square, in: progress.currentFEN) {
                progress.pendingPromotionFrom = selected
                progress.pendingPromotionTo = square
                SharedStorage.writeWidgetPuzzleProgress(progress)
                return MoveOutcome()
            }

            let isCapture = pieceAtSquare != nil
            let isCastle = isCastleMove(from: selected, to: square, in: progress.currentFEN)

            clearIntermediate(&progress)
            applyAndTrack(uci: "\(selected)\(square)", into: &progress)
            progress.lastMoveFrom = selected
            progress.lastMoveTo = square
            // The user's just-moved piece should animate immediately; clear
            // the previous opponent-response marker so the view no longer
            // treats that square as delayed.
            progress.opponentMoveTo = nil
            progress.selectedSquare = nil
            progress.solutionIndex += 1

            var justSolved = false

            if progress.solutionIndex >= playerMoves.count {
                progress.solved = true
                justSolved = true
                SharedStorage.writeDailySolvedDate(Date())
                SharedStorage.incrementWidgetSolvedCount()
            }

            SharedStorage.writeWidgetPuzzleProgress(progress)
            return MoveOutcome(
                pendingMoveSound: (isCapture: isCapture, isCastle: isCastle),
                justSolved: justSolved
            )
        }

        // Wrong destination — just clear selection. No red flash in widgets
        // because they can't animate; a stale flash would just look broken.
        WidgetSoundPlayer.playFailure()
        progress.selectedSquare = nil
        SharedStorage.writeWidgetPuzzleProgress(progress)
        return MoveOutcome()
    }

    /// Applies the opponent's queued response move (the ply immediately
    /// after the user's last move). No-op if there's nothing queued.
    @discardableResult
    static func applyOpponentResponseIfNeeded() -> MoveOutcome {
        guard let (initial, snapshot) = loadOrInitProgress(),
              let allMoves = snapshot.moves else { return MoveOutcome() }
        var progress = initial
        if progress.solved { return MoveOutcome() }
        let playerMoves = Array(allMoves.dropFirst())
        // Opponent responses live at odd indices — a normal user move bumps
        // `solutionIndex` by one, leaving it pointing at the opponent ply.
        guard progress.solutionIndex < playerMoves.count,
              progress.solutionIndex.isMultiple(of: 2) == false else { return MoveOutcome() }

        // Snapshot the post-user-move state so the widget can render it as
        // its own timeline entry. Without this the user's piece gets removed
        // from the ID map by the opponent's capture in the same intent, so
        // SwiftUI has no piece to animate along the c4→c8 path.
        progress.intermediateFEN = progress.currentFEN
        progress.intermediatePieceIDBySquare = progress.pieceIDBySquare
        progress.intermediateLastMoveFrom = progress.lastMoveFrom
        progress.intermediateLastMoveTo = progress.lastMoveTo
        progress.intermediateExpiresAt = Date().addingTimeInterval(0.6)

        let oppUCI = playerMoves[progress.solutionIndex]
        let fromSq = String(oppUCI.prefix(2))
        let toSq = String(oppUCI.dropFirst(2).prefix(2))
        let preMoveBoard = parsePlacement(progress.currentFEN)
        let isCapture = preMoveBoard[toSq] != nil
        let isCastle = isCastleMove(from: fromSq, to: toSq, in: progress.currentFEN)

        applyAndTrack(uci: oppUCI, into: &progress)
        progress.lastMoveFrom = fromSq
        progress.lastMoveTo = toSq
        progress.opponentMoveTo = toSq
        progress.solutionIndex += 1

        var justSolved = false
        if progress.solutionIndex >= playerMoves.count {
            progress.solved = true
            justSolved = true
            SharedStorage.writeDailySolvedDate(Date())
            SharedStorage.incrementWidgetSolvedCount()
        }

        SharedStorage.writeWidgetPuzzleProgress(progress)
        return MoveOutcome(pendingMoveSound: (isCapture: isCapture, isCastle: isCastle), justSolved: justSolved)
    }

    /// Completes a pending pawn promotion with the given piece kind. If the
    /// chosen piece doesn't match the puzzle's expected promotion, we treat
    /// it as a wrong move — matching `LiveChessBoardView`'s behavior. An
    /// exception applies on the final ply of a mate puzzle: any promotion
    /// choice that delivers checkmate is accepted, since some Lichess mate
    /// puzzles have multiple mating moves ("cooks") but only record one line.
    @discardableResult
    static func completePromotion(kind: String) -> MoveOutcome {
        guard let (initial, snapshot) = loadOrInitProgress(),
              let allMoves = snapshot.moves else { return MoveOutcome() }
        var progress = initial
        if progress.solved { return MoveOutcome() }

        guard let from = progress.pendingPromotionFrom,
              let to = progress.pendingPromotionTo else { return MoveOutcome() }

        let playerMoves = Array(allMoves.dropFirst())
        guard progress.solutionIndex < playerMoves.count else { return MoveOutcome() }
        let expected = playerMoves[progress.solutionIndex]
        let expectedFrom = String(expected.prefix(2))
        let expectedTo = String(expected.dropFirst(2).prefix(2))
        let expectedPromo: String? = expected.count >= 5
            ? String(expected.suffix(1)).lowercased()
            : nil

        let chosen = kind.lowercased()

        // Always clear the pending picker state so the widget can re-render.
        progress.pendingPromotionFrom = nil
        progress.pendingPromotionTo = nil

        let matchesExpected = (from == expectedFrom && to == expectedTo && chosen == expectedPromo)
        let isAlternateMate = !matchesExpected
            && progress.solutionIndex == playerMoves.count - 1
            && snapshot.themes?.contains("mate") == true
            && moveDeliversCheckmate(from: from, to: to, promotion: chosen.first, in: progress.currentFEN)

        var justSolved = false
        var pendingMoveSound: (isCapture: Bool, isCastle: Bool)?
        if matchesExpected || isAlternateMate {
            let preMoveBoard = parsePlacement(progress.currentFEN)
            let isCapture = preMoveBoard[to] != nil
            pendingMoveSound = (isCapture: isCapture, isCastle: false)

            clearIntermediate(&progress)
            applyAndTrack(uci: "\(from)\(to)\(chosen)", into: &progress)
            progress.lastMoveFrom = from
            progress.lastMoveTo = to
            progress.opponentMoveTo = nil
            progress.selectedSquare = nil
            progress.solutionIndex += 1

            if progress.solutionIndex >= playerMoves.count {
                progress.solved = true
                justSolved = true
                SharedStorage.writeDailySolvedDate(Date())
                SharedStorage.incrementWidgetSolvedCount()
            }
        } else {
            WidgetSoundPlayer.playFailure()
            progress.selectedSquare = nil
        }

        SharedStorage.writeWidgetPuzzleProgress(progress)
        return MoveOutcome(pendingMoveSound: pendingMoveSound, justSolved: justSolved)
    }

    /// Dismisses the promotion picker without making a move.
    static func cancelPromotion() {
        guard var progress = SharedStorage.readWidgetPuzzleProgress() else { return }
        progress.pendingPromotionFrom = nil
        progress.pendingPromotionTo = nil
        progress.selectedSquare = nil
        SharedStorage.writeWidgetPuzzleProgress(progress)
    }

    /// Resets today's daily puzzle back to its starting position, clearing
    /// the "solved today" flag so it can be solved again. Records a reset
    /// timestamp so the main app (and every other widget size) can revert
    /// their own solved state to match.
    static func resetDailyPuzzle() {
        SharedStorage.writeWidgetPuzzleProgress(nil)
        SharedStorage.writeDailySolvedDate(nil)
        SharedStorage.writeDailyPuzzleResetAt(Date())

        // Re-seed progress right away (rather than waiting for the next
        // `getTimeline` call) so the leading move's sound can be played here,
        // synchronously, while this intent's `perform()` is still running —
        // matching every other move sound in this file. A sound triggered
        // later from inside the timeline provider wouldn't be reliable: it
        // isn't guaranteed to run while the extension process is still alive
        // (see `WidgetSoundPlayer`'s note on deferred audio).
        //
        // `delayed: true` plays the variant with silence baked into the
        // start of the file: the move doesn't actually animate until the
        // timeline's intermediate entry renders moments after this intent
        // returns, and (per `WidgetSoundPlayer`) a code-side delay can't
        // reliably survive past `perform()` returning, so the gap has to be
        // baked into the audio file itself, same as the opponent-response
        // sound.
        if let (_, snapshot) = loadOrInitProgress(), let moves = snapshot.moves, !moves.isEmpty {
            let setup = moves[0]
            let fromSq = String(setup.prefix(2))
            let toSq = String(setup.dropFirst(2).prefix(2))
            let isCapture = parsePlacement(snapshot.fen)[toSq] != nil
            let isCastle = isCastleMove(from: fromSq, to: toSq, in: snapshot.fen)
            WidgetSoundPlayer.playMove(isCapture: isCapture, isCastle: isCastle, delayed: true)
        }

        WidgetCenter.shared.reloadAllTimelines()
    }

    /// True when moving the piece at `from` to `to` in the given FEN is a
    /// king moving two files (i.e. a castle) so the caller can pick the
    /// castling sound to play.
    static func isCastleMove(from: String, to: String, in fen: String) -> Bool {
        let board = parsePlacement(fen)
        guard let piece = board[from],
              Character(String(piece).lowercased()) == "k",
              let fromFile = from.first, let toFile = to.first else { return false }
        let fromIdx = Int(fromFile.asciiValue ?? 0) - Int(Character("a").asciiValue ?? 0)
        let toIdx = Int(toFile.asciiValue ?? 0) - Int(Character("a").asciiValue ?? 0)
        return abs(fromIdx - toIdx) == 2
    }

    /// True when moving the pawn on `from` to `to` in the given FEN would
    /// land on the last rank for that pawn's color.
    static func isPromotionMove(from: String, to: String, in fen: String) -> Bool {
        let board = parsePlacement(fen)
        guard let piece = board[from],
              Character(String(piece).lowercased()) == "p",
              let rank = Int(String(to.suffix(1))) else { return false }
        return piece.isUppercase ? (rank == 8) : (rank == 1)
    }

    /// True when moving the piece at `from` to `to` (with an optional
    /// promotion piece) delivers checkmate in the given FEN. Mirrors
    /// `LiveChessBoardView.moveDeliversCheckmate`, used to accept alternate
    /// mating moves on the final ply of a mate puzzle.
    static func moveDeliversCheckmate(from: String, to: String, promotion: Character? = nil, in fen: String) -> Bool {
        guard let position = Position(fen: fen) else { return false }
        var board = Board(position: position)
        guard let move = board.move(pieceAt: Square(from), to: Square(to)) else { return false }
        if let promotion, let kind = promotionKind(from: promotion), case .promotion = board.state {
            board.completePromotion(of: move, to: kind)
        }
        if case .checkmate = board.state { return true }
        return false
    }

    // MARK: Piece identity tracking
    //
    // Assigns a stable numeric ID to each piece so the widget view can drive
    // `.position()` animations across intent-triggered updates. When a piece
    // moves, its ID transfers from `from` to `to` — SwiftUI then interpolates
    // the position change instead of removing the old view and inserting a
    // new one.

    /// Assigns fresh IDs (0, 1, 2, …) to every piece on the board.
    /// Keys are sorted so the widget view's on-the-fly fallback map (used
    /// before any intent runs) matches this exactly — avoiding a flicker
    /// on the first tap where every piece would otherwise be treated as
    /// removed-and-reinserted.
    static func seedPieceIDs(from fen: String) -> (ids: [String: Int], next: Int) {
        var ids: [String: Int] = [:]
        var next = 0
        for sq in parsePlacement(fen).keys.sorted() {
            ids[sq] = next
            next += 1
        }
        return (ids, next)
    }

    /// Diffs `beforeFEN` against `afterFEN` and transfers piece IDs from
    /// vacated squares to newly-occupied ones. Handles normal moves,
    /// captures, en passant, castling (two piece transfers), and promotion
    /// (matches pawn → new piece by color).
    static func updatePieceIDs(
        _ ids: inout [String: Int],
        nextID: inout Int,
        from beforeFEN: String,
        to afterFEN: String
    ) {
        let before = parsePlacement(beforeFEN)
        let after = parsePlacement(afterFEN)

        var vanished: [(String, Character)] = []
        var appeared: [(String, Character)] = []
        for (sq, piece) in before where after[sq] != piece {
            vanished.append((sq, piece))
        }
        for (sq, piece) in after where before[sq] != piece {
            appeared.append((sq, piece))
        }

        // Build the new map from scratch so IDs assigned during transfer
        // aren't accidentally clobbered by later removals of "vanished"
        // squares (which may have been reassigned by a capture).
        var newIDs = ids
        for (sq, _) in vanished {
            newIDs.removeValue(forKey: sq)
        }

        func transfer(_ fromSq: String, _ toSq: String) {
            let id = ids[fromSq] ?? {
                let fresh = nextID
                nextID += 1
                return fresh
            }()
            newIDs[toSq] = id
        }

        // Pass 1: exact piece-char match (same color + kind).
        var vLeft: [(String, Character)] = []
        for (fromSq, piece) in vanished {
            if let idx = appeared.firstIndex(where: { $0.1 == piece }) {
                transfer(fromSq, appeared[idx].0)
                appeared.remove(at: idx)
            } else {
                vLeft.append((fromSq, piece))
            }
        }

        // Pass 2: color-only match (promotions: pawn → queen/knight/etc.).
        for (fromSq, piece) in vLeft {
            let isWhite = piece.isUppercase
            if let idx = appeared.firstIndex(where: { $0.1.isUppercase == isWhite }) {
                transfer(fromSq, appeared[idx].0)
                appeared.remove(at: idx)
            }
            // No match → captured piece with no successor; ID stays dropped.
        }

        // Anything still `appeared` had no source (rare — e.g. rebuild from
        // stale state). Assign fresh IDs so the piece still renders.
        for (toSq, _) in appeared where newIDs[toSq] == nil {
            newIDs[toSq] = nextID
            nextID += 1
        }

        ids = newIDs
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
    ///
    /// When `Board` is initialized from a FEN, ChessKit's `updateState()`
    /// treats the position as if `sideToMove` had just moved — i.e. it
    /// checks whether `sideToMove.opposite`'s king is in check, not the
    /// side actually on move. That's the opposite of what we need. To
    /// coax ChessKit into checking our king, we swap the side-to-move in
    /// the FEN and read `state` on the resulting Board.
    static func kingInCheckSquare(in fen: String) -> String? {
        let parts = fen.split(separator: " ").map(String.init)
        guard parts.count >= 2 else { return nil }
        var flippedParts = parts
        flippedParts[1] = (parts[1] == "w") ? "b" : "w"
        // En passant only applies on the ply immediately after the pawn's
        // double-step, so clear it when synthesizing a phantom opponent turn.
        if flippedParts.count >= 4 { flippedParts[3] = "-" }
        let flippedFEN = flippedParts.joined(separator: " ")

        guard let flippedPosition = Position(fen: flippedFEN) else { return nil }
        let flippedBoard = Board(position: flippedPosition)

        let color: Piece.Color
        switch flippedBoard.state {
        case .check(let c): color = c
        case .checkmate(let c): color = c
        default: return nil
        }
        return flippedBoard.position.pieces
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
