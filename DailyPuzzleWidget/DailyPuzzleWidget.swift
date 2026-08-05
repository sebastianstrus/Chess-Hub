//
//  DailyPuzzleWidget.swift
//  DailyPuzzleWidget
//
//  Created by Sebastian Strus on 2026-08-05.
//

import WidgetKit
import SwiftUI

// MARK: - Timeline Provider

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> DailyPuzzleEntry {
        DailyPuzzleEntry(date: Date(), snapshot: DailyPuzzleEntry.samplePuzzle, isSolved: false)
    }

    func getSnapshot(in context: Context, completion: @escaping (DailyPuzzleEntry) -> Void) {
        completion(currentEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DailyPuzzleEntry>) -> Void) {
        let entry = currentEntry()
        // Refresh at the next midnight so a fresh daily puzzle appears
        // without the user having to open the app.
        let nextMidnight = Calendar.current.nextDate(
            after: Date(),
            matching: DateComponents(hour: 0, minute: 0),
            matchingPolicy: .nextTime
        ) ?? Date().addingTimeInterval(60 * 60)
        completion(Timeline(entries: [entry], policy: .after(nextMidnight)))
    }

    private func currentEntry() -> DailyPuzzleEntry {
        let snapshot = SharedStorage.readDailyPuzzle()
        let solved = snapshot.map { SharedStorage.isSolved($0.id) } ?? false
        return DailyPuzzleEntry(date: Date(), snapshot: snapshot, isSolved: solved)
    }
}

// MARK: - Entry

struct DailyPuzzleEntry: TimelineEntry {
    let date: Date
    let snapshot: DailyPuzzleSnapshot?
    let isSolved: Bool

    static let samplePuzzle = DailyPuzzleSnapshot(
        id: "sample",
        fen: "r1bqkbnr/pppp1ppp/2n5/4p3/2B1P3/5N2/PPPP1PPP/RNBQK2R w KQkq - 0 1",
        rating: 1500,
        playerIsWhite: true,
        date: Date()
    )
}

// MARK: - Entry View

struct DailyPuzzleWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    var entry: Provider.Entry

    var body: some View {
        Group {
            switch family {
            case .systemSmall:
                smallLayout
            default:
                mediumLayout
            }
        }
        .widgetURL(SharedStorage.dailyPuzzleDeepLink)
    }

    // MARK: Small

    private var smallLayout: some View {
        VStack(spacing: 6) {
            header
            if let snapshot = entry.snapshot {
                WidgetChessBoard(fen: snapshot.fen, flipped: !snapshot.playerIsWhite)
                    .aspectRatio(1, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay(alignment: .topTrailing) {
                        if entry.isSolved { solvedBadge }
                    }
                footerCompact(snapshot: snapshot)
            } else {
                emptyState
            }
        }
    }

    // MARK: Medium

    private var mediumLayout: some View {
        HStack(spacing: 12) {
            if let snapshot = entry.snapshot {
                WidgetChessBoard(fen: snapshot.fen, flipped: !snapshot.playerIsWhite)
                    .aspectRatio(1, contentMode: .fit)
                    .frame(maxHeight: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay(alignment: .topTrailing) {
                        if entry.isSolved { solvedBadge }
                    }

                VStack(alignment: .leading, spacing: 6) {
                    header
                    Text("Puzzle #\(snapshot.id)")
                        .font(.system(size: 14, weight: .semibold))
                        .lineLimit(1)
                    Text(snapshot.playerIsWhite ? "White to move" : "Black to move")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    HStack(spacing: 6) {
                        Label("\(snapshot.rating)", systemImage: "star.fill")
                            .labelStyle(.titleAndIcon)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.yellow)
                        if entry.isSolved {
                            Label("Solved", systemImage: "checkmark.circle.fill")
                                .labelStyle(.titleAndIcon)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.green)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                emptyState
            }
        }
    }

    // MARK: Pieces

    private var header: some View {
        HStack(spacing: 4) {
            Image(systemName: "sparkles")
                .font(.system(size: 9, weight: .semibold))
            Text("DAILY PUZZLE")
                .font(.system(size: 10, weight: .bold))
                .tracking(1.2)
        }
        .foregroundStyle(.yellow)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func footerCompact(snapshot: DailyPuzzleSnapshot) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "star.fill")
                .font(.system(size: 9))
            Text("\(snapshot.rating)")
                .font(.system(size: 11, weight: .semibold))
            Spacer()
            if entry.isSolved {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(.green)
            }
        }
        .foregroundStyle(.secondary)
    }

    private var solvedBadge: some View {
        Image(systemName: "checkmark.circle.fill")
            .font(.system(size: 16, weight: .bold))
            .foregroundStyle(.green, .white)
            .padding(4)
    }

    private var emptyState: some View {
        VStack(spacing: 6) {
            Image(systemName: "square.grid.3x3")
                .font(.system(size: 28))
                .foregroundStyle(.secondary)
            Text("Open Chess Hub")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Widget Chess Board (Unicode based, no asset dependencies)

struct WidgetChessBoard: View {
    let fen: String
    let flipped: Bool

    private let lightSquare = Color(red: 0.93, green: 0.87, blue: 0.75)
    private let darkSquare  = Color(red: 0.55, green: 0.40, blue: 0.28)

    var body: some View {
        GeometryReader { geo in
            let sq = geo.size.width / 8
            let pieces = Self.parseFEN(fen)
            ZStack(alignment: .topLeading) {
                ForEach(0..<64, id: \.self) { idx in
                    let row = idx / 8
                    let col = idx % 8
                    Rectangle()
                        .fill((row + col).isMultiple(of: 2) ? lightSquare : darkSquare)
                        .frame(width: sq, height: sq)
                        .position(x: CGFloat(col) * sq + sq / 2,
                                  y: CGFloat(row) * sq + sq / 2)
                }
                ForEach(Array(pieces.enumerated()), id: \.offset) { index, piece in
                    if let piece = piece {
                        let row = flipped ? (7 - index / 8) : (index / 8)
                        let col = flipped ? (7 - index % 8) : (index % 8)
                        Text(String(piece))
                            .font(.system(size: sq * 0.85))
                            .minimumScaleFactor(0.5)
                            .foregroundStyle(piece.isUppercase ? Color.white : Color.black)
                            .shadow(color: piece.isUppercase ? .black.opacity(0.35) : .white.opacity(0.25), radius: 0.4)
                            .frame(width: sq, height: sq)
                            .position(x: CGFloat(col) * sq + sq / 2,
                                      y: CGFloat(row) * sq + sq / 2)
                    }
                }
            }
        }
        .drawingGroup()
    }

    /// Returns a 64-entry board where each cell is a chess piece unicode
    /// character (uppercase = white, lowercase = black) or nil for empty
    /// squares.
    private static func parseFEN(_ fen: String) -> [Character?] {
        var board: [Character?] = []
        guard let placement = fen.split(separator: " ").first else {
            return Array(repeating: nil, count: 64)
        }
        for row in placement.split(separator: "/") {
            for char in row {
                if let digit = char.wholeNumberValue {
                    board.append(contentsOf: Array(repeating: nil, count: digit))
                } else {
                    board.append(pieceGlyph(for: char))
                }
            }
        }
        while board.count < 64 { board.append(nil) }
        return board
    }

    private static func pieceGlyph(for char: Character) -> Character {
        switch char {
        case "K": return "\u{2654}"
        case "Q": return "\u{2655}"
        case "R": return "\u{2656}"
        case "B": return "\u{2657}"
        case "N": return "\u{2658}"
        case "P": return "\u{2659}"
        case "k": return "\u{265A}"
        case "q": return "\u{265B}"
        case "r": return "\u{265C}"
        case "b": return "\u{265D}"
        case "n": return "\u{265E}"
        case "p": return "\u{265F}"
        default:  return char
        }
    }
}

// MARK: - Widget Configuration

struct DailyPuzzleWidget: Widget {
    let kind: String = "DailyPuzzleWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            if #available(iOS 17.0, *) {
                DailyPuzzleWidgetEntryView(entry: entry)
                    .containerBackground(for: .widget) {
                        LinearGradient(
                            colors: [Color(red: 0.10, green: 0.10, blue: 0.12),
                                     Color(red: 0.05, green: 0.05, blue: 0.07)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    }
            } else {
                DailyPuzzleWidgetEntryView(entry: entry)
                    .padding()
                    .background(Color.black)
            }
        }
        .configurationDisplayName("Daily Puzzle")
        .description("Solve today's chess puzzle. Tap to open.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Preview

#Preview(as: .systemSmall) {
    DailyPuzzleWidget()
} timeline: {
    DailyPuzzleEntry(date: .now, snapshot: DailyPuzzleEntry.samplePuzzle, isSolved: false)
    DailyPuzzleEntry(date: .now, snapshot: DailyPuzzleEntry.samplePuzzle, isSolved: true)
}

#Preview(as: .systemMedium) {
    DailyPuzzleWidget()
} timeline: {
    DailyPuzzleEntry(date: .now, snapshot: DailyPuzzleEntry.samplePuzzle, isSolved: false)
}
