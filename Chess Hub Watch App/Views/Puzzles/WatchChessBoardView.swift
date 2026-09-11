import SwiftUI
import ChessKit

struct WatchChessBoardView: View {
    let board: Board
    let flipped: Bool
    @Binding var selected: Square?
    let legalMoves: [Square]
    let lastMove: (from: Square, to: Square)?
    let onSquareTap: (Square) -> Void

    @EnvironmentObject private var appState: AppState

    private static let selectedTint = Color.yellow.opacity(0.55)
    private static let legalDot = Color.black.opacity(0.35)
    private static let lastMoveTint = Color.yellow.opacity(0.28)

    var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<8, id: \.self) { displayRow in
                HStack(spacing: 0) {
                    ForEach(0..<8, id: \.self) { displayCol in
                        squareView(for: square(displayRow: displayRow, displayCol: displayCol))
                    }
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private func square(displayRow: Int, displayCol: Int) -> Square {
        let rank1 = flipped ? (displayRow + 1) : (8 - displayRow)
        let file1 = flipped ? (8 - displayCol) : (displayCol + 1)
        return Square(rawValue: (rank1 - 1) * 8 + (file1 - 1)) ?? .a1
    }

    @ViewBuilder
    private func squareView(for square: Square) -> some View {
        let isLight = square.color == .light
        let isSelected = selected == square
        let isLegal = legalMoves.contains(square)
        let isLastMove = lastMove.map { $0.from == square || $0.to == square } ?? false

        GeometryReader { geo in
            let size = min(geo.size.width, geo.size.height)
            ZStack {
                Rectangle().fill(isLight ? appState.boardTheme.lightSquare : appState.boardTheme.darkSquare)

                if isLastMove { Rectangle().fill(Self.lastMoveTint) }
                if isSelected { Rectangle().fill(Self.selectedTint) }

                if let piece = board.position.piece(at: square) {
                    Image(pieceImageName(piece))
                        .resizable()
                        .scaledToFit()
                        .padding(size * 0.02)
                }

                if isLegal {
                    if board.position.piece(at: square) != nil {
                        Circle()
                            .strokeBorder(Self.legalDot, lineWidth: max(1.5, size * 0.08))
                            .padding(size * 0.05)
                    } else {
                        Circle()
                            .fill(Self.legalDot)
                            .frame(width: size * 0.3, height: size * 0.3)
                    }
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .contentShape(Rectangle())
        .onTapGesture { onSquareTap(square) }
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
