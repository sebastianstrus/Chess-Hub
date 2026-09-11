import SwiftUI

struct HomeView: View {
    @Environment(PuzzleStore.self) private var store
    @State private var greeting = ""

    var body: some View {
        NavigationStack {
            ZStack {
                DS.Colors.background.ignoresSafeArea()
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 0) {
                        HeroHeaderView(greeting: greeting)
                            .padding(.bottom, DS.Spacing.xl)

                        StatsRowView()
                            .padding(.horizontal, DS.Spacing.lg)
                            .padding(.bottom, DS.Spacing.xl)

                        VStack(alignment: .leading, spacing: DS.Spacing.md) {
                            SectionHeader(title: String(localized: "Quick Challenge"), subtitle: String(localized: "Jump right in"))
                                .padding(.horizontal, DS.Spacing.lg)
                            
                            VStack(spacing: DS.Spacing.md) {
                                ARPuzzleCard()
                                DailyPuzzleCard()
                                PuzzleRushCard()
                            }
                            .padding(.horizontal, DS.Spacing.lg)
                        }
                        .padding(.bottom, DS.Spacing.xl)
                        
                        VStack(alignment: .leading, spacing: DS.Spacing.md) {
                            SectionHeader(title: String(localized: "Featured Categories"), subtitle: String(localized: "Choose your challenge"))
                                .padding(.horizontal, DS.Spacing.lg)
                            CategoryGridView()
                                .padding(.horizontal, DS.Spacing.lg)
                        }
                        .padding(.bottom, DS.Spacing.xl)

                        VStack(alignment: .leading, spacing: DS.Spacing.md) {
                            SectionHeader(title: String(localized: "Recently Solved"), subtitle: String(localized: "Review what you learned"))
                                .padding(.horizontal, DS.Spacing.lg)
                            RecentlySolvedSection()
                                .padding(.horizontal, DS.Spacing.lg)
                        }
                        .padding(.bottom, DS.Spacing.xxxl)
                    }
                }
            }
            .navigationBarHidden(true)
        }
        .onAppear { updateGreeting() }
    }

    private func updateGreeting() {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 0..<12: greeting = String(localized: "Good morning")
        case 12..<17: greeting = String(localized: "Good afternoon")
        default: greeting = String(localized: "Good evening")
        }
    }
}

// MARK: - Hero Header
struct HeroHeaderView: View {
    let greeting: String
    @State private var appeared = false

    var body: some View {
        ZStack(alignment: .bottom) {
            LinearGradient(colors: [DS.Colors.surfaceElevated, DS.Colors.background],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: 220)
                .overlay(ChessBoardPattern().opacity(0.05))
                .clipped()

            VStack {
                LinearGradient(colors: [DS.Colors.goldLight.opacity(0.8), DS.Colors.gold.opacity(0.3), .clear],
                               startPoint: .leading, endPoint: .trailing)
                    .frame(height: 2)
                Spacer()
            }

            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                    Text(greeting)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(DS.Colors.textTertiary)
                        .tracking(1).textCase(.uppercase)
                    Text(String(localized: "Chess Hub"))
                        .font(.system(size: 38, weight: .bold, design: .serif))
                        .foregroundStyle(LinearGradient(
                            colors: [DS.Colors.textPrimary, DS.Colors.textSecondary],
                            startPoint: .topLeading, endPoint: .bottomTrailing))
                    Text(String(localized: "Train your tactical vision"))
                        .font(.system(size: 14)).foregroundColor(DS.Colors.textTertiary)
                }
                Spacer()
                ZStack {
                    Circle().fill(DS.Colors.gold.opacity(0.1)).frame(width: 72, height: 72)
                        .overlay(Circle().strokeBorder(DS.Colors.gold.opacity(0.3), lineWidth: 1))
                    Text("♚").font(.system(size: 40)).foregroundColor(DS.Colors.gold)
                        .shadow(color: DS.Colors.gold.opacity(0.4), radius: 8)
                }
            }
            .padding(.horizontal, DS.Spacing.lg).padding(.bottom, DS.Spacing.lg)
            .opacity(appeared ? 1 : 0).offset(y: appeared ? 0 : 10)
        }
        .onAppear { withAnimation(.easeOut(duration: 0.5).delay(0.1)) { appeared = true } }
    }
}

// MARK: - Stats Row
struct StatsRowView: View {
    @Environment(PuzzleStore.self) private var store

    var body: some View {
        HStack(spacing: DS.Spacing.md) {
            StatPill(value: "\(store.puzzles.count)", label: String(localized: "Puzzles"), icon: "square.grid.2x2.fill")
            StatPill(value: "\(store.totalSolved)",   label: String(localized: "Solved"),  icon: "checkmark.circle.fill")
            StatPill(value: "\(store.totalFavorites)",label: String(localized: "Saved"),   icon: "heart.fill")
        }
    }
}

struct StatPill: View {
    let value: String; let label: String; let icon: String
    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 10)).foregroundColor(DS.Colors.gold)
                Text(value).font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundColor(DS.Colors.textPrimary)
            }
            Text(label).font(.system(size: 11, weight: .medium)).foregroundColor(DS.Colors.textTertiary)
        }
        .frame(maxWidth: .infinity).padding(.vertical, DS.Spacing.md)
        .background(DS.Colors.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
        .overlay(RoundedRectangle(cornerRadius: DS.Radius.md).strokeBorder(DS.Colors.border, lineWidth: 1))
    }
}

// MARK: - Section Header
struct SectionHeader: View {
    let title: String; let subtitle: String
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 20, weight: .semibold, design: .serif))
                .foregroundColor(DS.Colors.textPrimary)
            Text(subtitle).font(.system(size: 12, weight: .medium))
                .foregroundColor(DS.Colors.textTertiary).tracking(0.5)
        }
    }
}

// MARK: - Category Grid
struct CategoryGridView: View {
    @Environment(PuzzleStore.self) private var store
    @Environment(SubscriptionManager.self) private var subs
    @State private var showPaywall = false
    let columns = [GridItem(.flexible(), spacing: DS.Spacing.md), GridItem(.flexible(), spacing: DS.Spacing.md)]

    var body: some View {
        LazyVGrid(columns: columns, spacing: DS.Spacing.md) {
            ForEach(Array(PuzzleTheme.featured.enumerated()), id: \.element) { index, theme in
                let locked = theme.isPremium && !subs.isPremium
                if locked {
                    Button {
                        showPaywall = true
                    } label: {
                        CategoryCard(theme: theme, count: store.totalCount(forTheme: theme), index: index, isLocked: true)
                    }
                    .buttonStyle(.plain)
                } else {
                    NavigationLink(destination: PuzzleListView(theme: theme)) {
                        CategoryCard(theme: theme, count: store.totalCount(forTheme: theme), index: index, isLocked: false)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .fullScreenCover(isPresented: $showPaywall) {
            PaywallView()
                .environment(subs)
        }
    }
}

struct CategoryCard: View {
    @EnvironmentObject private var appState: AppState
    let theme: PuzzleTheme; let count: Int; let index: Int
    var isLocked: Bool = false
    @State private var appeared = false

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            RoundedRectangle(cornerRadius: DS.Radius.lg).fill(DS.Colors.surfaceElevated)
                .overlay(RoundedRectangle(cornerRadius: DS.Radius.lg).fill(
                    LinearGradient(colors: [theme.gradient[0].opacity(0.15), .clear],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)))
                .overlay(RoundedRectangle(cornerRadius: DS.Radius.lg).strokeBorder(
                    LinearGradient(colors: [theme.gradient[0].opacity(0.4), theme.gradient[1].opacity(0.1)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1))

            // Decorative piece
            VStack {
                HStack {
                    Spacer()
                    
                    Image(decorativePiece)
                        .renderingMode(.template)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 56, height: 56)
                        .foregroundColor(theme.gradient[0].opacity(0.15))
                        .rotationEffect(.degrees(-10))
                        .offset(x: -8, y: 26)
                };
                
                Spacer()
            }

            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                ZStack {
                    RoundedRectangle(cornerRadius: DS.Radius.sm)
                        .fill(LinearGradient(colors: theme.gradient, startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 36, height: 36)
                    Image(systemName: theme.icon).font(.system(size: 16, weight: .semibold)).foregroundColor(.white)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(theme.localizedName).font(.system(size: 15, weight: .semibold)).foregroundColor(DS.Colors.textPrimary)
                    Text("\(count) puzzle\(count == 1 ? "" : "s")").font(.system(size: 12, weight: .medium))
                        .foregroundColor(DS.Colors.textTertiary)
                }
            }.padding(DS.Spacing.md)

            if isLocked {
                VStack {
                    HStack {
                        Spacer()
                        Image(systemName: "lock.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(DS.Colors.gold)
                            .padding(6)
                            .background(DS.Colors.background.opacity(0.7))
                            .clipShape(Circle())
                            .overlay(Circle().strokeBorder(DS.Colors.gold.opacity(0.35), lineWidth: 1))
                            .padding(DS.Spacing.sm)
                    }
                    Spacer()
                }
            }
        }
        .frame(height: 130)
        .scaleEffect(appeared ? 1 : 0.9).opacity(appeared ? 1 : 0)
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.75).delay(Double(index) * 0.07)) { appeared = true }
        }
    }

    private var decorativePiece: String {
        let pieces: [(color: String, type: String)] = [
            ("w","P"), ("w","N"), ("w","B"), ("w","R"),
            ("b","Q"), ("b","K"), ("b","P"), ("b","N")
        ]
        let piece = pieces[index % pieces.count]
        return appState.pieceSet.assetName(colorChar: piece.color, typeChar: piece.type)
    }
}

// MARK: - Puzzle Rush Card
struct PuzzleRushCard: View {
    @Environment(PuzzleStore.self) private var store
    
    var body: some View {
        NavigationLink(destination: PuzzleRushView(store: store)) {
            HStack(spacing: DS.Spacing.md) {
                ZStack {
                    RoundedRectangle(cornerRadius: DS.Radius.md)
                        .fill(
                            LinearGradient(
                                colors: [DS.Colors.gold.opacity(0.2), DS.Colors.gold.opacity(0.05)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 72, height: 72)
                        .overlay(RoundedRectangle(cornerRadius: DS.Radius.md).strokeBorder(DS.Colors.gold.opacity(0.4), lineWidth: 1))
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 32))
                        .foregroundColor(DS.Colors.gold)
                }
                
                VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                    HStack(spacing: 4) {
                        Text(String(localized: "PUZZLE RUSH"))
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(DS.Colors.gold)
                            .tracking(1.5)
                        Image(systemName: "flame.fill")
                            .font(.system(size: 10))
                            .foregroundColor(DS.Colors.gold)
                    }
                    Text(String(localized: "Time Attack"))
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(DS.Colors.textPrimary)
                    Text(String(localized: "3 minutes · 3 lives"))
                        .font(.system(size: 13))
                        .foregroundColor(DS.Colors.textTertiary)
                }
                
                Spacer()
                
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(DS.Colors.textTertiary)
            }
            .padding(DS.Spacing.md)
            .background(DS.Colors.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.lg))
            .overlay(RoundedRectangle(cornerRadius: DS.Radius.lg).strokeBorder(DS.Colors.gold.opacity(0.25), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Daily Puzzle Card
struct DailyPuzzleCard: View {
    @Environment(PuzzleStore.self) private var store

    var puzzle: Puzzle? { store.dailyPuzzle }
    var isSolved: Bool { store.isDailyPuzzleSolved }

    var body: some View {
        if let puzzle = puzzle {
            NavigationLink(destination: PuzzleSolverView(puzzle: puzzle)) {
                HStack(spacing: DS.Spacing.md) {
                    ZStack {
                        RoundedRectangle(cornerRadius: DS.Radius.md)
                            .fill(DS.Colors.surface).frame(width: 72, height: 72)
                            .overlay(RoundedRectangle(cornerRadius: DS.Radius.md).strokeBorder(isSolved ? DS.Colors.success.opacity(0.4) : DS.Colors.border, lineWidth: 1))
                        StaticChessBoard(fen: puzzle.fen, flipped: !puzzle.playerIsWhite)
                            .frame(width: 56, height: 56)
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                    }
                    .frame(width: 72, height: 72)
                    VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                        HStack(spacing: 4) {
                            Text(String(localized: "DAILY PUZZLE")).font(.system(size: 10, weight: .bold))
                                .foregroundColor(DS.Colors.gold).tracking(1.5)
                            if isSolved {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 10))
                                    .foregroundColor(DS.Colors.success)
                            }
                        }
                        Text(String(localized: "Puzzle #\(puzzle.id)")).font(.system(size: 16, weight: .semibold))
                            .foregroundColor(DS.Colors.textPrimary)
                        Text(isSolved ? String(localized: "Completed today") : String(localized: "Rating \(puzzle.rating)")).font(.system(size: 13))
                            .foregroundColor(isSolved ? DS.Colors.success : DS.Colors.textTertiary)
                    }
                    Spacer()
                    if !isSolved {
                        RatingBadge(rating: puzzle.rating)
                    }
                    Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold))
                        .foregroundColor(DS.Colors.textTertiary)
                }
                .padding(DS.Spacing.md)
                .background(DS.Colors.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: DS.Radius.lg))
                .overlay(RoundedRectangle(cornerRadius: DS.Radius.lg).strokeBorder(DS.Colors.gold.opacity(0.25), lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - AR Puzzle Card
struct ARPuzzleCard: View {
    @Environment(PuzzleStore.self) private var store

    private var accent: Color { Color(red: 0.55, green: 0.45, blue: 0.95) }
    private var accentSoft: Color { Color(red: 0.35, green: 0.75, blue: 0.95) }

    private func pickPuzzle() -> Puzzle? {
        let unsolved = store.puzzles.filter { !store.isSolved($0.id) }
        return unsolved.randomElement() ?? store.puzzles.randomElement()
    }

    var body: some View {
        NavigationLink {
            if let puzzle = pickPuzzle() {
                PuzzleARView(puzzle: puzzle)
            }
        } label: {
            HStack(spacing: DS.Spacing.md) {
                ZStack {
                    RoundedRectangle(cornerRadius: DS.Radius.md)
                        .fill(
                            LinearGradient(
                                colors: [accent.opacity(0.28), accentSoft.opacity(0.08)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 72, height: 72)
                        .overlay(RoundedRectangle(cornerRadius: DS.Radius.md).strokeBorder(accent.opacity(0.45), lineWidth: 1))
                    Image(systemName: "arkit")
                        .font(.system(size: 32))
                        .foregroundColor(accent)
                }

                VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                    HStack(spacing: 4) {
                        Text(String(localized: "AUGMENTED REALITY"))
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(accent)
                            .tracking(1.5)
                        Image(systemName: "cube.transparent.fill")
                            .font(.system(size: 10))
                            .foregroundColor(accent)
                    }
                    Text(String(localized: "Play in AR"))
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(DS.Colors.textPrimary)
                    Text(String(localized: "Solve puzzles in your space"))
                        .font(.system(size: 13))
                        .foregroundColor(DS.Colors.textTertiary)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(DS.Colors.textTertiary)
            }
            .padding(DS.Spacing.md)
            .background(DS.Colors.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.lg))
            .overlay(RoundedRectangle(cornerRadius: DS.Radius.lg).strokeBorder(accent.opacity(0.3), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Shared UI Components

struct MiniChessBoard: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        GeometryReader { geo in
            let sq = geo.size.width / 8
            VStack(spacing: 0) {
                ForEach(0..<8, id: \.self) { row in
                    HStack(spacing: 0) {
                        ForEach(0..<8, id: \.self) { col in
                            Rectangle()
                                .fill((row + col).isMultiple(of: 2) ? appState.boardTheme.lightSquare : appState.boardTheme.darkSquare)
                                .frame(width: sq, height: sq)
                        }
                    }
                }
            }
        }
    }
}

struct RatingBadge: View {
    let rating: Int
    var body: some View {
        Text(rating.difficultyLabel)
            .font(.system(size: 10, weight: .semibold))
            .foregroundColor(rating.difficultyColor)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(rating.difficultyColor.opacity(0.15))
            .clipShape(Capsule())
            .overlay(Capsule().strokeBorder(rating.difficultyColor.opacity(0.4), lineWidth: 1))
            .fixedSize()
    }
}

struct ChessBoardPattern: View {
    private let squares = 12
    var body: some View {
        GeometryReader { geo in
            let size = geo.size.width / CGFloat(squares)
            VStack(spacing: 0) {
                ForEach(0..<squares, id: \.self) { row in
                    HStack(spacing: 0) {
                        ForEach(0..<squares, id: \.self) { col in
                            Rectangle()
                                .fill((row + col).isMultiple(of: 2) ? Color.white : Color.clear)
                                .frame(width: size, height: size)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Recently Solved Section
struct RecentlySolvedSection: View {
    @Environment(PuzzleStore.self) private var store
    
    var recentPuzzles: [Puzzle] { store.recentlySolved }
    
    var body: some View {
        if recentPuzzles.isEmpty {
            RecentlySolvedEmptyCard()
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: DS.Spacing.md) {
                    ForEach(Array(recentPuzzles.prefix(20).enumerated()), id: \.element.id) { index, puzzle in
                        NavigationLink(destination: PuzzleSolverView(puzzle: puzzle)) {
                            RecentlySolvedCard(puzzle: puzzle, index: index)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

struct RecentlySolvedCard: View {
    @Environment(PuzzleStore.self) private var store
    let puzzle: Puzzle
    let index: Int
    @State private var appeared = false
    
    var isFav: Bool { store.isFavorite(puzzle.id) }
    
    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            // Mini board
            ZStack {
                RoundedRectangle(cornerRadius: DS.Radius.md)
                    .fill(DS.Colors.surface)
                    .frame(width: 140, height: 140)
                    .overlay(RoundedRectangle(cornerRadius: DS.Radius.md).strokeBorder(DS.Colors.success.opacity(0.3), lineWidth: 1.5))
                StaticChessBoard(fen: puzzle.fen, flipped: !puzzle.playerIsWhite)
                    .frame(width: 120, height: 120)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                
                // Solved checkmark overlay
                VStack {
                    HStack {
                        Spacer()
                        ZStack {
                            Circle()
                                .fill(DS.Colors.success)
                                .frame(width: 28, height: 28)
                            Image(systemName: "checkmark")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.white)
                        }
                        .offset(x: -8, y: 8)
                    }
                    Spacer()
                }
            }
            
            VStack(alignment: .leading, spacing: 2) {
                Text(String(localized: "Puzzle #\(puzzle.id)"))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(DS.Colors.textPrimary)
                    .lineLimit(1)
                
                RatingBadge(rating: puzzle.rating)
            }
        }
        .frame(width: 140)
        .opacity(appeared ? 1 : 0)
        .offset(x: appeared ? 0 : -10)
        .onAppear {
            withAnimation(.easeOut(duration: 0.3).delay(Double(min(index, 10)) * 0.05)) {
                appeared = true
            }
        }
    }
}

struct RecentlySolvedEmptyCard: View {
    var body: some View {
        VStack(spacing: DS.Spacing.md) {
            ZStack {
                RoundedRectangle(cornerRadius: DS.Radius.md)
                    .fill(DS.Colors.surfaceElevated)
                    .frame(height: 100)
                    .overlay(RoundedRectangle(cornerRadius: DS.Radius.md).strokeBorder(DS.Colors.border, lineWidth: 1))
                
                HStack(spacing: DS.Spacing.md) {
                    ZStack {
                        Circle()
                            .fill(DS.Colors.success.opacity(0.1))
                            .frame(width: 56, height: 56)
                        Image(systemName: "checkmark.circle")
                            .font(.system(size: 28))
                            .foregroundColor(DS.Colors.success.opacity(0.5))
                    }
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text(String(localized: "No Solved Puzzles Yet"))
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(DS.Colors.textPrimary)
                        Text(String(localized: "Solve your first puzzle to see it here"))
                            .font(.system(size: 13))
                            .foregroundColor(DS.Colors.textSecondary)
                            .lineLimit(2)
                    }
                    Spacer()
                }
                .padding(DS.Spacing.md)
            }
        }
    }
}
