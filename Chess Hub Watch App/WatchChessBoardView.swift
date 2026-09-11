import SwiftUI
import ChessKit

struct WatchChessBoardView: View {
    let board: Board
    let flipped: Bool
    @Binding var selected: Square?
    let legalMoves: [Square]
    let lastMove: (from: Square, to: Square)?
    let onSquareTap: (Square) -> Void

    private static let lightSquare = Color(red: 0.93, green: 0.86, blue: 0.71)
    private static let darkSquare = Color(red: 0.55, green: 0.40, blue: 0.25)
    private static let selectedTint = Color.yellow.opacity(0.55)
    private static let legalDot = Color.black.opacity(0.35)
    private static let lastMoveTint = Color.yellow.opacity(0.25)

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let sq = side / 8

            ZStack(alignment: .topLeading) {
                ForEach(0..<64, id: \.self) { i in
                    let square = boardSquare(atIndex: i)
                    let point = position(for: square, sqSize: sq)
                    squareView(square: square, size: sq)
                        .offset(x: point.x, y: point.y)
                }
            }
            .frame(width: side, height: side)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
    }

    @ViewBuilder
    private func squareView(square: Square, size: CGFloat) -> some View {
        let isLight = square.color == .light
        let isSelected = selected == square
        let isLegal = legalMoves.contains(square)
        let isLastMove = lastMove.map { $0.from == square || $0.to == square } ?? false

        ZStack {
            Rectangle()
                .fill(isLight ? Self.lightSquare : Self.darkSquare)

            if isLastMove {
                Rectangle().fill(Self.lastMoveTint)
            }
            if isSelected {
                Rectangle().fill(Self.selectedTint)
            }

            if let piece = board.position.piece(at: square) {
                Text(pieceGlyph(piece))
                    .font(.system(size: size * 0.82))
                    .minimumScaleFactor(0.5)
                    .foregroundColor(piece.color == .white ? .white : .black)
                    .shadow(color: piece.color == .white ? .black.opacity(0.6) : .white.opacity(0.15),
                            radius: 0.5, x: 0, y: 0.5)
            }

            if isLegal {
                if board.position.piece(at: square) != nil {
                    Circle()
                        .strokeBorder(Self.legalDot, lineWidth: max(1.5, size * 0.06))
                        .padding(size * 0.05)
                } else {
                    Circle()
                        .fill(Self.legalDot)
                        .frame(width: size * 0.28, height: size * 0.28)
                }
            }
        }
        .frame(width: size, height: size)
        .contentShape(Rectangle())
        .onTapGesture { onSquareTap(square) }
    }

    private func position(for square: Square, sqSize: CGFloat) -> CGPoint {
        let file = square.file.number - 1
        let rank = square.rank.value - 1
        let col = flipped ? (7 - file) : file
        let row = flipped ? rank : (7 - rank)
        return CGPoint(x: CGFloat(col) * sqSize, y: CGFloat(row) * sqSize)
    }

    private func boardSquare(atIndex i: Int) -> Square {
        let row = i / 8
        let col = i % 8
        let file = flipped ? (7 - col) : col
        let rank = flipped ? row : (7 - row)
        return Square(rawValue: rank * 8 + file) ?? .a1
    }

    private func pieceGlyph(_ piece: Piece) -> String {
        switch (piece.color, piece.kind) {
        case (.white, .king):   return "\u{2654}"
        case (.white, .queen):  return "\u{2655}"
        case (.white, .rook):   return "\u{2656}"
        case (.white, .bishop): return "\u{2657}"
        case (.white, .knight): return "\u{2658}"
        case (.white, .pawn):   return "\u{2659}"
        case (.black, .king):   return "\u{265A}"
        case (.black, .queen):  return "\u{265B}"
        case (.black, .rook):   return "\u{265C}"
        case (.black, .bishop): return "\u{265D}"
        case (.black, .knight): return "\u{265E}"
        case (.black, .pawn):   return "\u{265F}"
        }
    }
}
