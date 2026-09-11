import Foundation

enum PuzzleData {
    static let all: [Puzzle] = [
        Puzzle(
            id: "0Crw1",
            fen: "r4r2/2p2p1k/p2p1b2/1p2p3/4P3/1P6/1PP1NKR1/R7 b - - 1 29",
            moves: ["f8g8", "a1h1", "f6h4", "h1h4"],
            rating: 1244
        ),
        Puzzle(
            id: "00sHx",
            fen: "q3k1nr/1pp1nQpp/3p4/1P2p3/4P3/B1PP1b2/B5PP/5K2 b k - 0 17",
            moves: ["e8d7", "a2e6", "d7d8", "f7f8"],
            rating: 1760
        ),
        Puzzle(
            id: "00sJ9",
            fen: "r3r1k1/p4ppp/2p2n2/1p6/3P1qb1/2NQR3/PPB2PP1/R1B3K1 w - - 5 18",
            moves: ["e3g3", "e8e1", "g1h2", "e1c1"],
            rating: 1508
        ),
        Puzzle(
            id: "00sO1",
            fen: "1k1r4/pp3pp1/2p1p3/4b3/P3n1P1/8/1PP1BP1P/2KRR3 w - - 2 21",
            moves: ["e2b5", "e4c3", "c1b1", "c3d1"],
            rating: 1078
        ),
        Puzzle(
            id: "00sVX",
            fen: "2r2rk1/pp2ppbp/6p1/3P4/2n2N2/1B2B3/P4PPP/2R2RK1 b - - 0 17",
            moves: ["c4e3", "f2e3", "c8c1", "f1c1"],
            rating: 1268
        ),
        Puzzle(
            id: "00sZ3",
            fen: "1r1r1nk1/1bqnbppp/p3p3/1p2P3/2pP4/P1N2NP1/1PB1QPBP/R2R2K1 b - - 6 18",
            moves: ["b7f3", "e2f3", "d7e5", "d4e5"],
            rating: 1145
        )
    ]
}
