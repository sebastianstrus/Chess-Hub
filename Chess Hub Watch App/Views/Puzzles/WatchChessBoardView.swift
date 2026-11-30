import SwiftUI
import ChessKit

// MARK: - Square helpers (watchOS target)
//
// Mirrors the helpers defined in the iPhone `LiveChessBoardView` so we can
// address squares by (file, rank) indices and by algebraic notation.

extension Square {
    /// 0-based file index (a=0 … h=7)
    var fileIndex: Int { Square.allCases.firstIndex(of: self)! % 8 }
    /// 0-based rank index (1=0 … 8=7)
    var rankIndex: Int { Square.allCases.firstIndex(of: self)! / 8 }

    static func from(fileIndex: Int, rankIndex: Int) -> Square {
        Square.allCases[rankIndex * 8 + fileIndex]
    }

    var algebraic: String {
        let files = ["a","b","c","d","e","f","g","h"]
        return "\(files[fileIndex])\(rankIndex + 1)"
    }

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

// MARK: - WatchChessBoardState

/// Owns the `Board` and a stable identity map so pieces can animate smoothly
/// between squares when their position in the pieces array reorders.
@Observable
final class WatchChessBoardState {
    var board: Board
    var lastMoveFrom: Square? = nil
    var lastMoveTo:   Square? = nil

    @ObservationIgnored private var pieceIdentities: [String: String] = [:]
    @ObservationIgnored private var nextPieceID = 0

    init(fen: String) {
        if let position = Position(fen: fen) {
            self.board = Board(position: position)
        } else {
            self.board = Board()
        }
        recordInitialPiecePositions()
    }

    func reset(fen: String) {
        if let position = Position(fen: fen) {
            board = Board(position: position)
        } else {
            board = Board()
        }
        pieceIdentities.removeAll()
        nextPieceID = 0
        lastMoveFrom = nil
        lastMoveTo = nil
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
        let pieces = board.position.pieces
        var result: [IdentifiablePiece] = []
        var usedIDs: Set<String> = []

        for piece in pieces {
            let currentKey = currentPieceKey(piece)
            if let id = pieceIdentities.first(where: { $0.value == currentKey && !usedIDs.contains($0.key) })?.key {
                usedIDs.insert(id)
                result.append(IdentifiablePiece(id: id, piece: piece))
            } else {
                let newID = "piece-\(nextPieceID)"
                nextPieceID += 1
                pieceIdentities[newID] = currentKey
                usedIDs.insert(newID)
                result.append(IdentifiablePiece(id: newID, piece: piece))
            }
        }
        return result
    }

    private func updatePieceIdentitiesAfterMove(from: Square, to: Square, wasPromotion: Bool, wasCastle: Bool) {
        guard let movedPiece = board.position.piece(at: to) else { return }

        // King identity: was at `from`, now at `to`.
        let kingOldKey: String
        if wasPromotion {
            let c = movedPiece.color == .white ? "w" : "b"
            kingOldKey = "\(c)P@\(from.algebraic)"
        } else {
            kingOldKey = currentPieceKey(movedPiece).replacingOccurrences(of: to.algebraic, with: from.algebraic)
        }
        let kingNewKey = currentPieceKey(movedPiece)
        if let id = pieceIdentities.first(where: { $0.value == kingOldKey })?.key {
            pieceIdentities[id] = kingNewKey
        }

        // Rook identity for castling — locate the rook that moved and update
        // its identity so it animates instead of teleporting.
        if wasCastle {
            let rank = to.rankIndex
            let isKingSide = to.fileIndex == 6
            let rookFromFile = isKingSide ? 7 : 0
            let rookToFile   = isKingSide ? 5 : 3
            let rookFrom = Square.from(fileIndex: rookFromFile, rankIndex: rank)
            let rookTo   = Square.from(fileIndex: rookToFile,   rankIndex: rank)
            if let rook = board.position.piece(at: rookTo) {
                let c = rook.color == .white ? "w" : "b"
                let rookOldKey = "\(c)R@\(rookFrom.algebraic)"
                let rookNewKey = "\(c)R@\(rookTo.algebraic)"
                if let id = pieceIdentities.first(where: { $0.value == rookOldKey })?.key {
                    pieceIdentities[id] = rookNewKey
                }
            }
        }

        // Clean up orphaned identities (captured pieces, including en-passant).
        let currentKeys = Set(board.position.pieces.map { currentPieceKey($0) })
        pieceIdentities = pieceIdentities.filter { currentKeys.contains($0.value) }
    }

    // MARK: Queries

    func piece(at square: Square) -> Piece? {
        board.position.piece(at: square)
    }

    func legalSquares(from square: Square) -> [Square] {
        board.legalMoves(forPieceAt: square)
    }

    func isPromotionMove(from: Square, to: Square) -> Bool {
        guard let piece = board.position.piece(at: from), piece.kind == .pawn else { return false }
        let toRankIdx = to.rankIndex
        return (piece.color == .white && toRankIdx == 7) || (piece.color == .black && toRankIdx == 0)
    }

    private func isCastlingMove(from: Square, to: Square) -> Bool {
        guard let piece = board.position.piece(at: from), piece.kind == .king else { return false }
        return from.rankIndex == to.rankIndex && abs(from.fileIndex - to.fileIndex) == 2
    }

    // MARK: Mutations

    /// Performs a move, plays the appropriate sound, and updates piece
    /// identities so animation lines up correctly.
    @discardableResult
    func move(from: Square, to: Square, promotion: Piece.Kind? = nil, animated: Bool = true) -> Bool {
        let isCapture = board.position.piece(at: to) != nil
        let isCastle  = isCastlingMove(from: from, to: to)

        SoundManager.shared.playMove(isCapture: isCapture, isCastle: isCastle)

        let performMove = {
            guard let move = self.board.move(pieceAt: from, to: to) else { return }
            var wasPromotion = false
            if let promotion, case .promotion = self.board.state {
                self.board.completePromotion(of: move, to: promotion)
                wasPromotion = true
            }
            self.updatePieceIdentitiesAfterMove(from: from, to: to, wasPromotion: wasPromotion, wasCastle: isCastle)
            self.lastMoveFrom = from
            self.lastMoveTo   = to
        }

        if animated {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                performMove()
            }
        } else {
            performMove()
        }
        return true
    }

    // MARK: UCI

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

// MARK: - WatchChessBoardView

struct WatchChessBoardView: View {
    let state: WatchChessBoardState
    let flipped: Bool
    @Binding var selected: Square?
    let legalMoves: [Square]
    let onSquareTap: (Square) -> Void

    @EnvironmentObject private var appState: AppState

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
                legalMoveLayer(sqSize: sqSize)
                pieceLayer(sqSize: sqSize)
            }
            .frame(width: size, height: size)
            .contentShape(Rectangle())
            .onTapGesture(coordinateSpace: .local) { loc in
                onSquareTap(displaySquare(point: loc, sqSize: sqSize))
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }

    // MARK: Board squares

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
        let fileLabels = flipped
            ? ["h","g","f","e","d","c","b","a"]
            : ["a","b","c","d","e","f","g","h"]

        ZStack(alignment: .topLeading) {
            ForEach(0..<8, id: \.self) { row in
                let rank = flipped ? "\(row + 1)" : "\(8 - row)"
                Text(rank)
                    .font(.system(size: sqSize * 0.28, weight: .bold))
                    .foregroundColor(labelColor(row: row, col: 0))
                    .position(x: sqSize * 0.18,
                              y: CGFloat(row) * sqSize + sqSize * 0.20)
            }
            ForEach(0..<8, id: \.self) { col in
                Text(fileLabels[col])
                    .font(.system(size: sqSize * 0.28, weight: .bold))
                    .foregroundColor(labelColor(row: 7, col: col))
                    .position(x: CGFloat(col) * sqSize + sqSize * 0.82,
                              y: 7 * sqSize + sqSize * 0.80)
            }
        }
        .allowsHitTesting(false)
    }

    private func labelColor(row: Int, col: Int) -> Color {
        ((row + col).isMultiple(of: 2) ? appState.boardTheme.darkSquare : appState.boardTheme.lightSquare).opacity(0.75)
    }

    // MARK: Legal move dots

    @ViewBuilder
    private func legalMoveLayer(sqSize: CGFloat) -> some View {
        ForEach(0..<legalMoves.count, id: \.self) { i in
            let dest       = legalMoves[i]
            let (row, col) = displayRowCol(dest)
            let isCapture  = state.piece(at: dest) != nil
            Group {
                if isCapture {
                    Circle()
                        .strokeBorder(Color.black.opacity(0.45), lineWidth: max(1.5, sqSize * 0.10))
                        .frame(width: sqSize * 0.92, height: sqSize * 0.92)
                } else {
                    Circle()
                        .fill(Color.black.opacity(0.35))
                        .frame(width: sqSize * 0.30, height: sqSize * 0.30)
                }
            }
            .position(x: CGFloat(col) * sqSize + sqSize / 2,
                      y: CGFloat(row) * sqSize + sqSize / 2)
            .allowsHitTesting(false)
        }
    }

    // MARK: Piece layer

    @ViewBuilder
    private func pieceLayer(sqSize: CGFloat) -> some View {
        let pieces = state.identifiablePieces()
        ForEach(pieces) { item in
            let piece = item.piece
            let (row, col) = displayRowCol(piece.square)
            pieceView(piece, sqSize: sqSize)
                .position(x: CGFloat(col) * sqSize + sqSize / 2,
                          y: CGFloat(row) * sqSize + sqSize / 2)
        }
    }

    @ViewBuilder
    private func pieceView(_ piece: Piece, sqSize: CGFloat) -> some View {
        Image(pieceImageName(piece))
            .resizable()
            .scaledToFit()
            .frame(width: sqSize, height: sqSize)
            .shadow(color: .black.opacity(0.25), radius: 1, x: 0, y: 1)
    }

    // MARK: Coordinate conversion

    private func displaySquare(row: Int, col: Int) -> Square {
        let fileIdx = flipped ? (7 - col) : col
        let rankIdx = flipped ? row       : (7 - row)
        return Square.from(fileIndex: fileIdx, rankIndex: rankIdx)
    }

    private func displaySquare(point: CGPoint, sqSize: CGFloat) -> Square {
        let col = max(0, min(7, Int(point.x / sqSize)))
        let row = max(0, min(7, Int(point.y / sqSize)))
        return displaySquare(row: row, col: col)
    }

    private func displayRowCol(_ square: Square) -> (row: Int, col: Int) {
        let fileIdx = square.fileIndex
        let rankIdx = square.rankIndex
        let col = flipped ? (7 - fileIdx) : fileIdx
        let row = flipped ? rankIdx       : (7 - rankIdx)
        return (row, col)
    }

    private func squareColor(row: Int, col: Int, sq: Square) -> Color {
        let isLight = (row + col).isMultiple(of: 2)
        let base    = isLight ? appState.boardTheme.lightSquare : appState.boardTheme.darkSquare

        if sq == selected {
            return isLight ? Color(hex: "#F6F669") : Color(hex: "#BBCC44")
        }
        if sq == state.lastMoveFrom || sq == state.lastMoveTo {
            return isLight ? Color(hex: "#CDD16E") : Color(hex: "#AAAA44")
        }
        return base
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
}
