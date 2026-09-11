import SwiftUI

struct ContentView: View {
    var body: some View {
        NavigationStack {
            List(PuzzleData.all) { puzzle in
                NavigationLink {
                    WatchPuzzleSolverView(puzzle: puzzle)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Puzzle #\(puzzle.id)")
                                .font(.system(size: 13, weight: .semibold))
                            Text("Rating \(puzzle.rating)")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: puzzle.playerIsWhite ? "circle.fill" : "circle")
                            .foregroundStyle(puzzle.playerIsWhite ? .white : .gray)
                            .font(.system(size: 10))
                    }
                }
            }
            .navigationTitle("Puzzles")
        }
    }
}

#Preview {
    ContentView()
}
