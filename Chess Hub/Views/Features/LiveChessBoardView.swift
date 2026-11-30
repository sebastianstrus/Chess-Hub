import SwiftUI
import ChessKit

// MARK: - LiveChessBoardView
//
// Library: chesskit-app/chesskit-swift
// SPM:     https://github.com/chesskit-app/chesskit-swift
//
// Square is an ENUM with cases .a1 … .h8 (not a struct with a string init).
// Piece.Color and Piece.Kind are NESTED types inside Piece.
// board.position.pieces(for:) returns [Piece] as a PROPERTY (not a function call).
// Square has no `.description` — use rank/file properties or allSquares index math.

// MARK: - Square helpers
// Square is an enum; we map to/from (file: 0-7, rank: 0-7) via its index.

extension Square {
    /// 0-based file index (a=0 … h=7)
    var fileIndex: Int { Square.allCases.firstIndex(of: self)! % 8 }
    /// 0-based rank index (1=0 … 8=7)My re
    var rankIndex: Int { Square.allCases.firstIndex(of: self)! / 8 }

    /// Build a Square from 0-based file and rank indices.
    static func from(fileIndex: Int, rankIndex: Int) -> Square {
        Square.allCases[rankIndex * 8 + fileIndex]
    }

    /// Algebraic notation string e.g. "e2"
    var algebraic: String {
        let files = ["a","b","c","d","e","f","g","h"]
        return "\(files[fileIndex])\(rankIndex + 1)"
    }

    /// Init from algebraic string e.g. "e2". Returns nil on bad input.
    static func from(_ notation: String) -> Square? {
        let files = ["a","b","c","d","e","f","g","h"]
        guard notation.count == 2,
              let fileIdx = files.firstIndex(of: String(notation.prefix(1))),
              let rank    = Int(String(notation.suffix(1))),
              (1...8).contains(rank) else { return nil }
        return from(fileIndex: fileIdx, rankIndex: rank - 1)
    }
}

// MARK: - Identifiable Piece Wrapper

struct IdentifiablePiece: Identifiable {
    let id: String
    let piece: Piece
}

// MARK: - ChessBoardState

@Observable
final class ChessBoardState {
    var board: Board
    var selectedSquare: Square? = nil
    var legalDestinations: [Square] = []
    var lastMoveFrom: Square? = nil
    var lastMoveTo:   Square? = nil
    var draggingFrom: Square? = nil
    var isDragging:   Bool = false
    var opponentMoved: Bool = false
    var wrongFlash:   Bool = false
    var solutionIndex: Int = 0
    
    // Track piece identities: maps stable ID -> piece key (type@square).
    // Marked `@ObservationIgnored` because `identifiablePieces()` mutates
    // these from inside the view body — with default observation tracking
    // that mutation trips AttributeGraph's "setting value during update"
    // whenever an unrelated store change causes an extra body evaluation.
    @ObservationIgnored private var pieceIdentities: [String: String] = [:]
    @ObservationIgnored private var nextPieceID = 0

    init(fen: String) {
        if let position = Position(fen: fen) {
            self.board = Board(position: position)
        } else {
            self.board = Board()
        }
        // Initialize piece identities with starting positions
        recordInitialPiecePositions()
    }
    
    private func recordInitialPiecePositions() {
        for piece in board.position.pieces {
            let id = "piece-\(nextPieceID)"
            nextPieceID += 1
            pieceIdentities[id] = currentPieceKey(piece)
        }
    }
    
    private func currentPieceKey(_ piece: Piece) -> String {
        let c = piece.color == .white ? "w" : "b"
        let k: String
        switch piece.kind {
        case .king:   k = "K"
        case .queen:  k = "Q"
        case .rook:   k = "R"
        case .bishop: k = "B"
        case .knight: k = "N"
        case .pawn:   k = "P"
        }
        return "\(c)\(k)@\(piece.square.algebraic)"
    }
    
    func identifiablePieces() -> [IdentifiablePiece] {
        let pieces = allPieces()
        var result: [IdentifiablePiece] = []
        var usedIDs: Set<String> = []
        
        for piece in pieces {
            let currentKey = currentPieceKey(piece)
            
            // Find the ID that currently points to this piece
            if let id = pieceIdentities.first(where: { $0.value == currentKey && !usedIDs.contains($0.key) })?.key {
                usedIDs.insert(id)
                result.append(IdentifiablePiece(id: id, piece: piece))
            } else {
                // New piece (e.g., from promotion) - assign new ID
                let newID = "piece-\(nextPieceID)"
                nextPieceID += 1
                pieceIdentities[newID] = currentKey
                usedIDs.insert(newID)
                result.append(IdentifiablePiece(id: newID, piece: piece))
            }
        }
        
        return result
    }
    
    func updatePieceIdentitiesAfterMove(from: Square, to: Square, wasPromotion: Bool = false) {
        // Update the identity map AFTER the move has happened
        guard let movedPiece = board.position.piece(at: to) else { return }

        let oldKey: String
        if wasPromotion {
            // Before promotion the piece was a pawn on `from`
            let c = movedPiece.color == .white ? "w" : "b"
            oldKey = "\(c)P@\(from.algebraic)"
        } else {
            oldKey = currentPieceKey(movedPiece).replacingOccurrences(of: to.algebraic, with: from.algebraic)
        }
        let newKey = currentPieceKey(movedPiece)

        // Find the ID that was tracking the piece and update it
        if let id = pieceIdentities.first(where: { $0.value == oldKey })?.key {
            pieceIdentities[id] = newKey
        }

        // Clean up any orphaned identities (captured pieces)
        let currentKeys = Set(allPieces().map { currentPieceKey($0) })
        pieceIdentities = pieceIdentities.filter { currentKeys.contains($0.value) }
    }

    // MARK: Board queries

    /// Returns the square of the king currently in check, or nil if no check.
    var kingInCheckSquare: Square? {
        switch board.state {
        case .check(let color):
            return allPieces().first { $0.kind == .king && $0.color == color }?.square
        case .checkmate(let color):
            return allPieces().first { $0.kind == .king && $0.color == color }?.square
        default:
            return nil
        }
    }

    func allPieces() -> [Piece] {
        board.position.pieces
    }

    func piece(at square: Square) -> Piece? {
        board.position.piece(at: square)
    }

    func legalSquares(from square: Square) -> [Square] {
        board.legalMoves(forPieceAt: square)
    }
    
    /// Check if a move is a castling move
    private func isCastlingMove(from: Square, to: Square) -> Bool {
        guard let piece = board.position.piece(at: from) else { return false }
        
        // Must be a king
        guard piece.kind == .king else { return false }
        
        // Castling moves the king 2 squares horizontally
        let fromFileIdx = from.fileIndex
        let toFileIdx = to.fileIndex
        let fromRankIdx = from.rankIndex
        let toRankIdx = to.rankIndex
        
        // Same rank, and 2 squares horizontally
        return fromRankIdx == toRankIdx && abs(fromFileIdx - toFileIdx) == 2
    }

    // MARK: Mutations

    func move(from: Square, to: Square, promotion: Piece.Kind? = nil, animated: Bool = false) {
        // Check move type before making the move
        let isCapture = board.position.piece(at: to) != nil
        let isCastle = isCastlingMove(from: from, to: to)

        // Play move sound with haptic feedback
        SoundManager.shared.playMove(isCapture: isCapture, isCastle: isCastle)

        let performMove = {
            if let move = self.board.move(pieceAt: from, to: to) {
                var wasPromotion = false
                if let promotion, case .promotion = self.board.state {
                    self.board.completePromotion(of: move, to: promotion)
                    wasPromotion = true
                }
                self.updatePieceIdentitiesAfterMove(from: from, to: to, wasPromotion: wasPromotion)
            }
        }

        if animated {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                performMove()
            }
        } else {
            performMove()
        }
    }

    /// Returns true if moving the piece at `from` to `to` would be a pawn promotion.
    func isPromotionMove(from: Square, to: Square) -> Bool {
        guard let piece = board.position.piece(at: from), piece.kind == .pawn else { return false }
        let toRankIdx = to.rankIndex
        return (piece.color == .white && toRankIdx == 7) || (piece.color == .black && toRankIdx == 0)
    }

    // MARK: UCI parsing

    /// Parse "e2e4" or "e7e8q" → (from, to, promotion). Promotion kind is nil if no promotion suffix.
    func parseUCI(_ uci: String) -> (from: Square, to: Square, promotion: Piece.Kind?)? {
        guard uci.count >= 4 else { return nil }
        let chars   = Array(uci)
        let fromStr = String(chars[0...1])
        let toStr   = String(chars[2...3])
        guard let from = Square.from(fromStr),
              let to   = Square.from(toStr) else { return nil }

        var promotion: Piece.Kind? = nil
        if uci.count >= 5 {
            switch chars[4] {
            case "q", "Q": promotion = .queen
            case "r", "R": promotion = .rook
            case "b", "B": promotion = .bishop
            case "n", "N": promotion = .knight
            default: promotion = nil
            }
        }
        return (from, to, promotion)
    }
}

// MARK: - LiveChessBoardView

struct LiveChessBoardView: View {

    let puzzle: Puzzle
    let onMoveResult: (Bool) -> Void
    /// When true, highlight the source square of the expected player move.
    @Binding var showHint: Bool

    @EnvironmentObject private var appState: AppState
    @State private var state: ChessBoardState
    @State private var boardFlipped: Bool
    @State private var dragLocation: CGPoint = .zero
    @State private var pendingPromotion: PendingPromotion? = nil
    @State private var didSetup = false

    private struct PendingPromotion: Equatable {
        let from: Square
        let to: Square
    }

    init(
        puzzle: Puzzle,
        showHint: Binding<Bool> = .constant(false),
        onMoveResult: @escaping (Bool) -> Void
    ) {
        self.puzzle       = puzzle
        self._showHint    = showHint
        self.onMoveResult = onMoveResult
        _state        = State(initialValue: ChessBoardState(fen: puzzle.fen))
        _boardFlipped = State(initialValue: !puzzle.playerIsWhite)
    }

    // Chess boards are always laid out a→h left to right, even when
    // the interface language is right-to-left (Arabic, Hebrew, Urdu).
    var body: some View {
        boardBody
            .environment(\.layoutDirection, .leftToRight)
    }

    @ViewBuilder
    private var boardBody: some View {
        GeometryReader { geo in
            let size   = min(geo.size.width, geo.size.height)
            let sqSize = size / 8

            ZStack(alignment: .topLeading) {
                boardLayer(sqSize: sqSize)
                checkGlowLayer(sqSize: sqSize)
                hintLayer(sqSize: sqSize)
                legalMoveLayer(sqSize: sqSize)
                pieceLayer(sqSize: sqSize)

                // Floating dragged piece
                if state.isDragging,
                   let from  = state.draggingFrom,
                   let piece = state.piece(at: from) {
                    pieceView(piece, sqSize: sqSize)
                        .scaleEffect(1.18)
                        .shadow(color: .black.opacity(0.5), radius: 8, x: 0, y: 4)
                        .position(dragLocation)
                        .allowsHitTesting(false)
                }

                // Wrong-move red flash
                if state.wrongFlash {
                    Color.red.opacity(0.18)
                        .frame(width: size, height: size)
                        .allowsHitTesting(false)
                }

                // Promotion piece picker
                if pendingPromotion != nil {
                    promotionPickerLayer(size: size, sqSize: sqSize)
                }
            }
            .frame(width: size, height: size)
            .gesture(
                DragGesture(minimumDistance: 4, coordinateSpace: .local)
                    .onChanged { v in onDragChanged(v, sqSize: sqSize) }
                    .onEnded   { v in onDragEnded(v,   sqSize: sqSize) }
            )
            .contentShape(Rectangle())
            .onTapGesture(coordinateSpace: .local) { loc in
                onTap(loc, sqSize: sqSize)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .onAppear {
            guard !didSetup else { return }
            didSetup = true
            setupPuzzle()
        }
    }

    // MARK: - Board layer

    @ViewBuilder
    private func boardLayer(sqSize: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(0..<64, id: \.self) { idx in
                let row = idx / 8
                let col = idx % 8
                let sq  = displaySquare(row: row, col: col)
                Rectangle()
                    .fill(squareColor(row: row, col: col, sq: sq))
                    .frame(width: sqSize, height: sqSize)
                    .position(x: CGFloat(col) * sqSize + sqSize / 2,
                              y: CGFloat(row) * sqSize + sqSize / 2)
            }
            coordinateLabels(sqSize: sqSize)
        }
    }

    @ViewBuilder
    private func coordinateLabels(sqSize: CGFloat) -> some View {
        let fileLabels = boardFlipped
            ? ["h","g","f","e","d","c","b","a"]
            : ["a","b","c","d","e","f","g","h"]

        ZStack(alignment: .topLeading) {
            ForEach(0..<8, id: \.self) { row in
                let rank  = boardFlipped ? "\(row + 1)" : "\(8 - row)"
                Text(rank)
                    .font(.system(size: sqSize * 0.20, weight: .bold))
                    .foregroundColor(labelColor(row: row, col: 0))
                    .position(x: sqSize * 0.15,
                              y: CGFloat(row) * sqSize + sqSize * 0.18)
            }
            ForEach(0..<8, id: \.self) { col in
                Text(fileLabels[col])
                    .font(.system(size: sqSize * 0.20, weight: .bold))
                    .foregroundColor(labelColor(row: 7, col: col))
                    .position(x: CGFloat(col) * sqSize + sqSize * 0.85,
                              y: 7 * sqSize + sqSize * 0.82)
            }
        }
    }

    private func labelColor(row: Int, col: Int) -> Color {
        ((row + col).isMultiple(of: 2) ? appState.boardTheme.darkSquare : appState.boardTheme.lightSquare).opacity(0.6)
    }

    // MARK: - Legal move indicators

    @ViewBuilder
    private func legalMoveLayer(sqSize: CGFloat) -> some View {
        ForEach(0..<state.legalDestinations.count, id: \.self) { i in
            let dest       = state.legalDestinations[i]
            let (row, col) = displayRowCol(dest)
            let isCapture  = state.piece(at: dest) != nil
            Group {
                if isCapture {
                    Circle()
                        .strokeBorder(DS.Colors.gold.opacity(0.75), lineWidth: sqSize * 0.10)
                        .frame(width: sqSize * 0.92, height: sqSize * 0.92)
                } else {
                    Circle()
                        .fill(DS.Colors.gold.opacity(0.45))
                        .frame(width: sqSize * 0.30, height: sqSize * 0.30)
                }
            }
            .position(x: CGFloat(col) * sqSize + sqSize / 2,
                      y: CGFloat(row) * sqSize + sqSize / 2)
            .allowsHitTesting(false)
        }
    }

    // MARK: - Piece layer

    @ViewBuilder
    private func pieceLayer(sqSize: CGFloat) -> some View {
        let identifiablePieces = state.identifiablePieces()
        // ID = stable piece identity based on starting position
        // This prevents SwiftUI from animating position changes when the array
        // reorders after a move (which caused pieces to swap with animation).
        ForEach(identifiablePieces) { item in
            let piece = item.piece
            let (row, col) = displayRowCol(piece.square)
            let isGhost    = state.isDragging && state.draggingFrom == piece.square
            pieceView(piece, sqSize: sqSize)
                .opacity(isGhost ? 0.20 : 1.0)
                .position(x: CGFloat(col) * sqSize + sqSize / 2,
                          y: CGFloat(row) * sqSize + sqSize / 2)
        }
    }

    // MARK: - Hint layer

    /// The source/destination squares of the expected player move, or nil if
    /// there is no active player move to hint at (opponent hasn't finished
    /// setup, or the puzzle is complete).
    private var hintSquares: (from: Square, to: Square)? {
        guard state.opponentMoved,
              state.solutionIndex < puzzle.playerMoves.count else { return nil }
        let uci = puzzle.playerMoves[state.solutionIndex]
        guard let parsed = state.parseUCI(uci) else { return nil }
        return (parsed.from, parsed.to)
    }

    @ViewBuilder
    private func hintLayer(sqSize: CGFloat) -> some View {
        if showHint, let hint = hintSquares {
            let (fromRow, fromCol) = displayRowCol(hint.from)
            PulsingHintHighlight(sqSize: sqSize)
                .position(
                    x: CGFloat(fromCol) * sqSize + sqSize / 2,
                    y: CGFloat(fromRow) * sqSize + sqSize / 2
                )
                .allowsHitTesting(false)
                .transition(.opacity.animation(.easeInOut(duration: 0.2)))
        }
    }

    /// Red radial glow on the king's square when in check — same as lichess.
    @ViewBuilder
    private func checkGlowLayer(sqSize: CGFloat) -> some View {
        if let checkSquare = state.kingInCheckSquare {
            let (row, col) = displayRowCol(checkSquare)
            ZStack {
                // Outer soft glow
                RadialGradient(
                    colors: [
                        Color.red.opacity(0.75),
                        Color.red.opacity(0.45),
                        Color.red.opacity(0.0)
                    ],
                    center: .center,
                    startRadius: sqSize * 0.05,
                    endRadius: sqSize * 0.72
                )
                .frame(width: sqSize * 1.5, height: sqSize * 1.5)
                .blendMode(.multiply)
            }
            .position(
                x: CGFloat(col) * sqSize + sqSize / 2,
                y: CGFloat(row) * sqSize + sqSize / 2
            )
            .allowsHitTesting(false)
            .id(checkSquare)
            .transition(.opacity.animation(.easeInOut(duration: 0.2)))
        }
    }

    /// Renders a piece using the cburnett SVG piece set from lichess.
    /// Files must be added to the Xcode project with names: wK, wQ, wR, wB, wN, wP,
    ///                                                       bK, bQ, bR, bB, bN, bP
    /// Download from: https://github.com/lichess-org/lila/tree/master/public/piece/cburnett
    @ViewBuilder
    private func pieceView(_ piece: Piece, sqSize: CGFloat) -> some View {
        let name = pieceImageName(piece)
        Image(name)
            .resizable()
            .scaledToFit()
            .frame(width: sqSize, height: sqSize)
            .shadow(color: .black.opacity(0.3), radius: 1, x: 0, y: 1)
    }

    // MARK: - Promotion picker

    private static let promotionKinds: [Piece.Kind] = [.queen, .knight, .rook, .bishop]

    /// (row, col) squares occupied by promotion picker pieces, in the given order.
    private func promotionPickerSquares(for pending: PendingPromotion) -> [(row: Int, col: Int)] {
        let (destRow, destCol) = displayRowCol(pending.to)
        // Direction extends into the board from the promotion edge.
        let dir = destRow == 0 ? 1 : -1
        return (0..<Self.promotionKinds.count).map { i in
            (row: destRow + i * dir, col: destCol)
        }
    }

    @ViewBuilder
    private func promotionPickerLayer(size: CGFloat, sqSize: CGFloat) -> some View {
        if let pending = pendingPromotion {
            // Dim the rest of the board so the picker stands out.
            Color.black.opacity(0.55)
                .frame(width: size, height: size)
                .clipShape(Rectangle())
                .transition(.opacity)

            let squares = promotionPickerSquares(for: pending)
            let playerColor: Piece.Color = puzzle.playerIsWhite ? .white : .black

            ForEach(0..<Self.promotionKinds.count, id: \.self) { i in
                let kind = Self.promotionKinds[i]
                let rc = squares[i]
                let piece = Piece(kind, color: playerColor, square: pending.to)
                ZStack {
                    Circle()
                        .fill(Color.white)
                        .shadow(color: .black.opacity(0.35), radius: 4, x: 0, y: 2)
                    Image(pieceImageName(piece))
                        .resizable()
                        .scaledToFit()
                        .padding(sqSize * 0.08)
                }
                .frame(width: sqSize * 0.94, height: sqSize * 0.94)
                .position(x: CGFloat(rc.col) * sqSize + sqSize / 2,
                          y: CGFloat(rc.row) * sqSize + sqSize / 2)
            }
        }
    }

    private func handlePromotionPickerTap(_ loc: CGPoint, sqSize: CGFloat) {
        guard let pending = pendingPromotion else { return }
        let col = max(0, min(7, Int(loc.x / sqSize)))
        let row = max(0, min(7, Int(loc.y / sqSize)))
        let squares = promotionPickerSquares(for: pending)

        if let idx = squares.firstIndex(where: { $0.row == row && $0.col == col }) {
            let kind = Self.promotionKinds[idx]
            withAnimation(.easeInOut(duration: 0.2)) {
                pendingPromotion = nil
            }
            SoundManager.shared.playSelection()
            performPlayerMove(from: pending.from, to: pending.to, promotion: kind)
        } else {
            // Tap outside picker cancels
            withAnimation(.easeInOut(duration: 0.2)) {
                pendingPromotion = nil
            }
        }
    }

    // MARK: - Gesture handlers

    private func onDragChanged(_ v: DragGesture.Value, sqSize: CGFloat) {
        if pendingPromotion != nil { return }
        if !state.isDragging {
            let sq = displaySquare(point: v.startLocation, sqSize: sqSize)
            guard let piece = state.piece(at: sq), isPlayerPiece(piece) else { return }

            // Haptic feedback when picking up a piece
            SoundManager.shared.playSelection()

            state.isDragging        = true
            state.draggingFrom      = sq
            state.selectedSquare    = sq
            state.legalDestinations = state.legalSquares(from: sq)
        }
        dragLocation = v.location
    }

    private func onDragEnded(_ v: DragGesture.Value, sqSize: CGFloat) {
        defer { state.isDragging = false; state.draggingFrom = nil; dragLocation = .zero }
        if pendingPromotion != nil { return }
        guard let from = state.draggingFrom else { return }
        let to = displaySquare(point: v.location, sqSize: sqSize)
        // Releasing on the origin square cancels the drag instead of counting as a wrong move.
        if to == from {
            state.selectedSquare    = nil
            state.legalDestinations = []
            return
        }
        tryMove(from: from, to: to, isDrag: true)
    }

    private func onTap(_ loc: CGPoint, sqSize: CGFloat) {
        if pendingPromotion != nil {
            // Cancel promotion picker if tap is outside piece column
            handlePromotionPickerTap(loc, sqSize: sqSize)
            return
        }
        let tapped = displaySquare(point: loc, sqSize: sqSize)
        if let sel = state.selectedSquare {
            if state.legalDestinations.contains(tapped) {
                tryMove(from: sel, to: tapped)
            } else if let piece = state.piece(at: tapped), isPlayerPiece(piece) {
                // Haptic feedback when selecting a different piece
                SoundManager.shared.playSelection()
                state.selectedSquare    = tapped
                state.legalDestinations = state.legalSquares(from: tapped)
            } else {
                state.selectedSquare    = nil
                state.legalDestinations = []
            }
        } else if let piece = state.piece(at: tapped), isPlayerPiece(piece) {
            // Haptic feedback when selecting a piece
            SoundManager.shared.playSelection()
            state.selectedSquare    = tapped
            state.legalDestinations = state.legalSquares(from: tapped)
        }
    }

    // MARK: - Move logic

    private func tryMove(from: Square, to: Square, isDrag: Bool = false) {
        state.selectedSquare    = nil
        state.legalDestinations = []

        // Promotion moves must go through the picker so the user selects a piece.
        if state.isPromotionMove(from: from, to: to)
            && state.legalSquares(from: from).contains(to) {
            withAnimation(.easeInOut(duration: 0.2)) {
                pendingPromotion = PendingPromotion(from: from, to: to)
            }
            return
        }

        performPlayerMove(from: from, to: to, promotion: nil, isDrag: isDrag)
    }

    private func performPlayerMove(from: Square, to: Square, promotion: Piece.Kind?, isDrag: Bool = false) {
        guard state.solutionIndex < puzzle.playerMoves.count else { return }
        let expected = puzzle.playerMoves[state.solutionIndex]
        guard let (expFrom, expTo, expPromotion) = state.parseUCI(expected) else { return }

        let matchesExpected = (from == expFrom && to == expTo && promotion == expPromotion)
        // Accept any legal checkmating move on the final ply of a mate puzzle,
        // since some Lichess mate puzzles have multiple mating moves ("cooks")
        // but only record one line.
        let isAlternateMate = !matchesExpected
            && state.solutionIndex == puzzle.playerMoves.count - 1
            && puzzle.themes.contains("mate")
            && moveDeliversCheckmate(from: from, to: to, promotion: promotion)

        if matchesExpected || isAlternateMate {
            state.move(from: from, to: to, promotion: promotion, animated: !isDrag)
            state.lastMoveFrom   = from
            state.lastMoveTo     = to
            state.solutionIndex += 1

            // Check if puzzle is fully solved
            if state.solutionIndex >= puzzle.playerMoves.count {
                // Puzzle completed - play success sound
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    SoundManager.shared.playSuccess()
                }
            }

            onMoveResult(true)

            if state.solutionIndex < puzzle.playerMoves.count {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
                    playOpponentResponse()
                }
            }
        } else {
            // Wrong move - play failure sound with haptic
            SoundManager.shared.playFailure()

            withAnimation(.easeIn(duration: 0.08))             { state.wrongFlash = true  }
            withAnimation(.easeOut(duration: 0.4).delay(0.08)) { state.wrongFlash = false }
            onMoveResult(false)
        }
    }

    private func moveDeliversCheckmate(from: Square, to: Square, promotion: Piece.Kind? = nil) -> Bool {
        var scratch = state.board
        guard let move = scratch.move(pieceAt: from, to: to) else { return false }
        if let promotion, case .promotion = scratch.state {
            scratch.completePromotion(of: move, to: promotion)
        }
        if case .checkmate = scratch.state { return true }
        return false
    }

    private func playOpponentResponse() {
        guard state.solutionIndex < puzzle.playerMoves.count else { return }
        let uci = puzzle.playerMoves[state.solutionIndex]
        guard let (from, to, promotion) = state.parseUCI(uci) else { return }
        state.move(from: from, to: to, promotion: promotion, animated: true)
        withAnimation(.easeInOut(duration: 0.01)) {
            state.lastMoveFrom = from
            state.lastMoveTo   = to
        }
        state.solutionIndex += 1
    }

    // MARK: - Setup

    private func setupPuzzle() {
        boardFlipped          = !puzzle.playerIsWhite
        state.solutionIndex   = 0
        state.opponentMoved   = false

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            let uci = puzzle.opponentFirstMove
            guard let (from, to, promotion) = state.parseUCI(uci) else { return }
            state.move(from: from, to: to, promotion: promotion, animated: true)
            state.lastMoveFrom  = from
            state.lastMoveTo    = to
            state.opponentMoved = true
        }
    }

    // MARK: - Helpers

    private func isPlayerPiece(_ piece: Piece) -> Bool {
        guard state.opponentMoved else { return false }
        let playerColor: Piece.Color = puzzle.playerIsWhite ? .white : .black
        return piece.color == playerColor
    }

    // MARK: - Coordinate conversion

    /// Display (row, col) → Square, accounting for board flip.
    /// Row 0 = top of screen. Col 0 = left of screen.
    private func displaySquare(row: Int, col: Int) -> Square {
        let fileIdx = boardFlipped ? (7 - col) : col
        let rankIdx = boardFlipped ? row        : (7 - row)
        return Square.from(fileIndex: fileIdx, rankIndex: rankIdx)
    }

    /// CGPoint → Square.
    private func displaySquare(point: CGPoint, sqSize: CGFloat) -> Square {
        let col = max(0, min(7, Int(point.x / sqSize)))
        let row = max(0, min(7, Int(point.y / sqSize)))
        return displaySquare(row: row, col: col)
    }

    /// Square → display (row, col), accounting for board flip.
    private func displayRowCol(_ square: Square) -> (row: Int, col: Int) {
        let fileIdx = square.fileIndex
        let rankIdx = square.rankIndex
        let col = boardFlipped ? (7 - fileIdx) : fileIdx
        let row = boardFlipped ? rankIdx        : (7 - rankIdx)
        return (row, col)
    }

    private func squareColor(row: Int, col: Int, sq: Square) -> Color {
        let isLight = (row + col).isMultiple(of: 2)
        let base    = isLight ? appState.boardTheme.lightSquare : appState.boardTheme.darkSquare

        // Selected square: bright yellow highlight
        if sq == state.selectedSquare {
            return isLight ? Color(hex: "#F6F669") : Color(hex: "#BBCC44")
        }

        // Last move highlight: subtle yellow-green, like lichess
        // Light squares get a pale yellow, dark squares get a muted olive green
        if sq == state.lastMoveFrom || sq == state.lastMoveTo {
            return isLight ? Color(hex: "#CDD16E") : Color(hex: "#AAAA44")
        }

        return base
    }

    // MARK: - Piece image names
    // Assets are namespaced under Pieces/<set>/, so the returned name is
    // e.g. "cburnett/wK". The active set comes from AppState.pieceSet.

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
}

// MARK: - PulsingHintHighlight

/// Gold source-square highlight that fades in and out to draw attention.
/// Owns its own animation state so the pulse restarts cleanly each time
/// the hint appears.
private struct PulsingHintHighlight: View {
    let sqSize: CGFloat
    @State private var pulse: Bool = false

    var body: some View {
        ZStack {
            RadialGradient(
                colors: [
                    DS.Colors.gold.opacity(0.55),
                    DS.Colors.gold.opacity(0.30),
                    DS.Colors.gold.opacity(0.0)
                ],
                center: .center,
                startRadius: sqSize * 0.05,
                endRadius: sqSize * 0.70
            )
            .frame(width: sqSize * 1.4, height: sqSize * 1.4)
            .blendMode(.plusLighter)

            RoundedRectangle(cornerRadius: sqSize * 0.10)
                .strokeBorder(DS.Colors.gold.opacity(0.9), lineWidth: sqSize * 0.06)
                .frame(width: sqSize * 0.92, height: sqSize * 0.92)
        }
        .opacity(pulse ? 1.0 : 0.30)
        .animation(.easeInOut(duration: 0.45).repeatForever(autoreverses: true), value: pulse)
        .onAppear { pulse = true }
    }
}

