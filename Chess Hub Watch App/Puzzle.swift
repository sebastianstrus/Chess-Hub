import Foundation

struct Puzzle: Codable, Identifiable, Equatable {
    let id: String
    let fen: String
    let moves: [String]
    let rating: Int

    var opponentFirstMove: String { moves[0] }
    var playerMoves: [String] { Array(moves.dropFirst()) }

    var playerIsWhite: Bool {
        let parts = fen.split(separator: " ")
        guard parts.count > 1 else { return true }
        return parts[1] == "b"
    }

    static func == (lhs: Puzzle, rhs: Puzzle) -> Bool { lhs.id == rhs.id }
}
