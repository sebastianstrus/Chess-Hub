import SwiftUI

// MARK: - PuzzleTheme
// Maps the app's UI categories to Lichess theme tag strings.
// Add / remove cases freely — just keep lichessKey in sync.

enum PuzzleTheme: String, CaseIterable, Identifiable {

    // Checkmate themes
    case mateIn1        = "Mate in 1"
    case mateIn2        = "Mate in 2"
    case mateIn3        = "Mate in 3"
    case mateIn4        = "Mate in 4"
    case mateIn5        = "Mate in 5"

    // Tactical motifs
    case fork             = "Fork"
    case pin              = "Pin"
    case skewer           = "Skewer"
    case discoveredAttack = "Discovered Attack"
    case discoveredCheck  = "Discovered Check"
    case doubleCheck      = "Double Check"
    case sacrifice        = "Sacrifice"
    case backRankMate     = "Back Rank Mate"
    case hangingPiece     = "Hanging Piece"
    case deflection       = "Deflection"
    case attraction       = "Attraction"
    case clearance        = "Clearance"
    case intermezzo       = "Intermezzo"
    case trappedPiece     = "Trapped Piece"
    case capturingDefender = "Capturing the Defender"
    case zugzwang         = "Zugzwang"
    case quietMove        = "Quiet Move"
    case defensiveMove    = "Defensive Move"
    case advancedPawn     = "Advanced Pawn"
    case promotion        = "Promotion"
    case kingsideAttack   = "Kingside Attack"
    case queensideAttack  = "Queenside Attack"
    case exposedKing      = "Exposed King"
    case attackingF2F7    = "Attacking f2/f7"
    case operaMate        = "Opera Mate"
    case pillsburysMate   = "Pillsbury's Mate"

    // Endgame
    case pawnEndgame      = "Pawn Endgame"
    case rookEndgame      = "Rook Endgame"
    case bishopEndgame    = "Bishop Endgame"
    case knightEndgame    = "Knight Endgame"
    case queenEndgame     = "Queen Endgame"
    case queenRookEndgame = "Queen & Rook Endgame"
    case otherEndgame     = "Other Endgame"

    // Game phase
    case opening          = "Opening"
    case otherMiddlegame  = "Middlegame"

    // Special
    case favorites        = "Favorites"

    var id: String { rawValue }

    /// Looks up the case whose `lichessKey` matches the given raw puzzle tag.
    init?(lichessKey: String) {
        guard let match = Self.allCases.first(where: { $0.lichessKey == lichessKey }) else {
            return nil
        }
        self = match
    }

    /// Localized display name
    var localizedName: String {
        String(localized: String.LocalizationValue(rawValue))
    }

    /// The exact string used in Lichess theme tags
    var lichessKey: String {
        switch self {
        case .mateIn1:          return "mateIn1"
        case .mateIn2:          return "mateIn2"
        case .mateIn3:          return "mateIn3"
        case .mateIn4:          return "mateIn4"
        case .mateIn5:          return "mateIn5"
        case .fork:             return "fork"
        case .pin:              return "pin"
        case .skewer:           return "skewer"
        case .discoveredAttack: return "discoveredAttack"
        case .discoveredCheck:  return "discoveredCheck"
        case .doubleCheck:      return "doubleCheck"
        case .sacrifice:        return "sacrifice"
        case .backRankMate:     return "backRankMate"
        case .hangingPiece:     return "hangingPiece"
        case .deflection:       return "deflection"
        case .attraction:       return "attraction"
        case .clearance:        return "clearance"
        case .intermezzo:       return "intermezzo"
        case .trappedPiece:     return "trappedPiece"
        case .capturingDefender: return "capturingDefender"
        case .zugzwang:         return "zugzwang"
        case .quietMove:        return "quietMove"
        case .defensiveMove:    return "defensiveMove"
        case .advancedPawn:     return "advancedPawn"
        case .promotion:        return "promotion"
        case .kingsideAttack:   return "kingsideAttack"
        case .queensideAttack:  return "queensideAttack"
        case .exposedKing:      return "exposedKing"
        case .attackingF2F7:    return "attackingF2F7"
        case .operaMate:        return "operaMate"
        case .pillsburysMate:   return "pillsburysMate"
        case .pawnEndgame:      return "pawnEndgame"
        case .rookEndgame:      return "rookEndgame"
        case .bishopEndgame:    return "bishopEndgame"
        case .knightEndgame:    return "knightEndgame"
        case .queenEndgame:     return "queenEndgame"
        case .queenRookEndgame: return "queenRookEndgame"
        case .otherEndgame:     return "otherEndgame"
        case .opening:          return "opening"
        case .otherMiddlegame:  return "otherMiddlegame"
        case .favorites:        return ""
        }
    }

    var icon: String {
        switch self {
        case .mateIn1:          return "bolt.fill"
        case .mateIn2:          return "2.circle.fill"
        case .mateIn3:          return "3.circle.fill"
        case .mateIn4:          return "4.circle.fill"
        case .mateIn5:          return "5.circle.fill"
        case .fork:             return "arrow.triangle.branch"
        case .pin:              return "pin.fill"
        case .skewer:           return "arrow.right.to.line"
        case .discoveredAttack: return "eye.fill"
        case .discoveredCheck:  return "eye.trianglebadge.exclamationmark.fill"
        case .doubleCheck:      return "asterisk.circle.fill"
        case .sacrifice:        return "flame.fill"
        case .backRankMate:     return "arrow.down.to.line"
        case .hangingPiece:     return "exclamationmark.triangle.fill"
        case .deflection:       return "arrow.uturn.right"
        case .attraction:       return "scope"
        case .clearance:        return "eraser.fill"
        case .intermezzo:       return "arrow.triangle.2.circlepath"
        case .trappedPiece:     return "lock.square.fill"
        case .capturingDefender: return "target"
        case .zugzwang:         return "lock.fill"
        case .quietMove:        return "pause.circle.fill"
        case .defensiveMove:    return "shield.fill"
        case .advancedPawn:     return "arrow.up.circle.fill"
        case .promotion:        return "star.circle.fill"
        case .kingsideAttack:   return "arrow.right.square.fill"
        case .queensideAttack:  return "arrow.left.square.fill"
        case .exposedKing:      return "shield.slash.fill"
        case .attackingF2F7:    return "bolt.square.fill"
        case .operaMate:        return "theatermasks.fill"
        case .pillsburysMate:   return "flag.checkered"
        case .pawnEndgame:      return "arrowtriangle.up.fill"
        case .rookEndgame:      return "building.columns.fill"
        case .bishopEndgame:    return "triangle.fill"
        case .knightEndgame:    return "hare.fill"
        case .queenEndgame:     return "crown.fill"
        case .queenRookEndgame: return "square.stack.fill"
        case .otherEndgame:     return "questionmark.diamond.fill"
        case .opening:          return "book.fill"
        case .otherMiddlegame:  return "questionmark.square.fill"
        case .favorites:        return "heart.fill"
        }
    }

    var gradient: [Color] {
        switch self {
        case .mateIn1:          return [Color(hex: "#E8C96A"), Color(hex: "#8A6830")]
        case .mateIn2:          return [Color(hex: "#D4A853"), Color(hex: "#8A6020")]
        case .mateIn3:          return [Color(hex: "#A0B8D0"), Color(hex: "#5A7A9A")]
        case .mateIn4:          return [Color(hex: "#9A8FC0"), Color(hex: "#5A4A8A")]
        case .mateIn5:          return [Color(hex: "#7A6FA0"), Color(hex: "#3A2A6A")]
        case .fork:             return [Color(hex: "#7EC88A"), Color(hex: "#3A7A48")]
        case .pin:              return [Color(hex: "#E09060"), Color(hex: "#904020")]
        case .skewer:           return [Color(hex: "#60B0D0"), Color(hex: "#2A6888")]
        case .discoveredAttack: return [Color(hex: "#D080C0"), Color(hex: "#804080")]
        case .discoveredCheck:  return [Color(hex: "#D0609A"), Color(hex: "#80305A")]
        case .doubleCheck:      return [Color(hex: "#D8507A"), Color(hex: "#803048")]
        case .sacrifice:        return [Color(hex: "#E06060"), Color(hex: "#902020")]
        case .backRankMate:     return [Color(hex: "#C0D070"), Color(hex: "#708030")]
        case .hangingPiece:     return [Color(hex: "#E0A040"), Color(hex: "#906000")]
        case .deflection:       return [Color(hex: "#80C0B0"), Color(hex: "#307868")]
        case .attraction:       return [Color(hex: "#C89AD0"), Color(hex: "#704090")]
        case .clearance:        return [Color(hex: "#A8D0C0"), Color(hex: "#487860")]
        case .intermezzo:       return [Color(hex: "#80B0D0"), Color(hex: "#305878")]
        case .trappedPiece:     return [Color(hex: "#C0B080"), Color(hex: "#786030")]
        case .capturingDefender: return [Color(hex: "#D08880"), Color(hex: "#904840")]
        case .zugzwang:         return [Color(hex: "#909090"), Color(hex: "#404040")]
        case .quietMove:        return [Color(hex: "#A8B0C0"), Color(hex: "#5A6478")]
        case .defensiveMove:    return [Color(hex: "#8FB0A0"), Color(hex: "#40685A")]
        case .advancedPawn:     return [Color(hex: "#A8C878"), Color(hex: "#5A7A30")]
        case .promotion:        return [Color(hex: "#D8C878"), Color(hex: "#807030")]
        case .kingsideAttack:   return [Color(hex: "#E08050"), Color(hex: "#904010")]
        case .queensideAttack:  return [Color(hex: "#C06090"), Color(hex: "#702050")]
        case .exposedKing:      return [Color(hex: "#D07070"), Color(hex: "#904040")]
        case .attackingF2F7:    return [Color(hex: "#E0906A"), Color(hex: "#90502A")]
        case .operaMate:        return [Color(hex: "#C08060"), Color(hex: "#7A4030")]
        case .pillsburysMate:   return [Color(hex: "#A090C0"), Color(hex: "#5A4A80")]
        case .pawnEndgame:      return [Color(hex: "#B8C8A0"), Color(hex: "#607850")]
        case .rookEndgame:      return [Color(hex: "#B0A888"), Color(hex: "#6A5A38")]
        case .bishopEndgame:    return [Color(hex: "#C0A8D0"), Color(hex: "#6A4A80")]
        case .knightEndgame:    return [Color(hex: "#D0B080"), Color(hex: "#8A6030")]
        case .queenEndgame:     return [Color(hex: "#E0A8C0"), Color(hex: "#904868")]
        case .queenRookEndgame: return [Color(hex: "#C0A0A8"), Color(hex: "#705058")]
        case .otherEndgame:     return [Color(hex: "#A0A8B0"), Color(hex: "#585F68")]
        case .opening:          return [Color(hex: "#D9B382"), Color(hex: "#8F6B3A")]
        case .otherMiddlegame:  return [Color(hex: "#A8A0B0"), Color(hex: "#5C5468")]
        case .favorites:        return [Color(hex: "#E07080"), Color(hex: "#A03050")]
        }
    }

    var difficulty: String {
        let difficultyKey: String
        switch self {
        case .mateIn1:          difficultyKey = "Beginner"
        case .mateIn2:          difficultyKey = "Intermediate"
        case .mateIn3:          difficultyKey = "Advanced"
        case .mateIn4:          difficultyKey = "Expert"
        case .mateIn5:          difficultyKey = "Expert"
        case .backRankMate:     difficultyKey = "Beginner"
        case .hangingPiece:     difficultyKey = "Beginner"
        case .fork:             difficultyKey = "Intermediate"
        case .pin:              difficultyKey = "Intermediate"
        case .deflection:       difficultyKey = "Intermediate"
        case .sacrifice:        difficultyKey = "Advanced"
        case .skewer:           difficultyKey = "Advanced"
        case .discoveredAttack: difficultyKey = "Advanced"
        case .discoveredCheck:  difficultyKey = "Advanced"
        case .doubleCheck:      difficultyKey = "Expert"
        case .attraction:       difficultyKey = "Advanced"
        case .clearance:        difficultyKey = "Advanced"
        case .intermezzo:       difficultyKey = "Advanced"
        case .trappedPiece:     difficultyKey = "Intermediate"
        case .capturingDefender: difficultyKey = "Advanced"
        case .zugzwang:         difficultyKey = "Expert"
        case .quietMove:        difficultyKey = "Advanced"
        case .defensiveMove:    difficultyKey = "Intermediate"
        case .advancedPawn:     difficultyKey = "Intermediate"
        case .promotion:        difficultyKey = "Intermediate"
        case .kingsideAttack:   difficultyKey = "Advanced"
        case .queensideAttack:  difficultyKey = "Advanced"
        case .exposedKing:      difficultyKey = "Advanced"
        case .attackingF2F7:    difficultyKey = "Intermediate"
        case .operaMate:        difficultyKey = "Advanced"
        case .pillsburysMate:   difficultyKey = "Advanced"
        case .pawnEndgame:      difficultyKey = "Variable"
        case .rookEndgame:      difficultyKey = "Variable"
        case .bishopEndgame:    difficultyKey = "Variable"
        case .knightEndgame:    difficultyKey = "Variable"
        case .queenEndgame:     difficultyKey = "Variable"
        case .queenRookEndgame: difficultyKey = "Variable"
        case .otherEndgame:     difficultyKey = "Variable"
        case .opening:          difficultyKey = "Variable"
        case .otherMiddlegame:  difficultyKey = "Variable"
        case .favorites:        difficultyKey = "Your picks"
        }
        return String(localized: String.LocalizationValue(difficultyKey))
    }

    var description: String {
        let descriptionKey: String
        switch self {
        case .mateIn1:          descriptionKey = "Find the single move that delivers checkmate."
        case .mateIn2:          descriptionKey = "Two-move combinations leading to checkmate."
        case .mateIn3:          descriptionKey = "Calculate three moves ahead to force mate."
        case .mateIn4:          descriptionKey = "Deep four-move sequences ending in checkmate."
        case .mateIn5:          descriptionKey = "Five-move sequences that demand precise calculation."
        case .fork:             descriptionKey = "Attack two pieces simultaneously with one move."
        case .pin:              descriptionKey = "Restrict a piece that shields a more valuable one."
        case .skewer:           descriptionKey = "Attack a valuable piece forcing it to expose another."
        case .discoveredAttack: descriptionKey = "Unmask a hidden attack by moving a blocking piece."
        case .discoveredCheck:  descriptionKey = "Reveal a hidden check by moving a blocking piece."
        case .doubleCheck:      descriptionKey = "Deliver check from two pieces at once, forcing the king to move."
        case .sacrifice:        descriptionKey = "Give up material to gain a decisive advantage."
        case .backRankMate:     descriptionKey = "Exploit a king trapped on the back rank."
        case .hangingPiece:     descriptionKey = "Capture an undefended piece."
        case .deflection:       descriptionKey = "Lure a defending piece away from its duty."
        case .attraction:       descriptionKey = "Lure an enemy piece onto a square where it becomes vulnerable."
        case .clearance:        descriptionKey = "Move a piece out of the way to clear a square or line."
        case .intermezzo:       descriptionKey = "Insert an urgent in-between move before continuing your plan."
        case .trappedPiece:     descriptionKey = "Trap an enemy piece with no safe squares to escape to."
        case .capturingDefender: descriptionKey = "Remove the piece that defends a key square or piece."
        case .zugzwang:         descriptionKey = "Any move worsens your opponent's position — force them to move."
        case .quietMove:        descriptionKey = "Spot the subtle move that wins without checks or captures."
        case .defensiveMove:    descriptionKey = "Find the best defensive resource against your opponent's threats."
        case .advancedPawn:     descriptionKey = "Exploit a pawn that has pushed deep into enemy territory."
        case .promotion:        descriptionKey = "Push a pawn all the way to promotion."
        case .kingsideAttack:   descriptionKey = "Storm the kingside to expose the enemy king."
        case .queensideAttack:  descriptionKey = "Launch a pawn storm against the queenside."
        case .exposedKing:      descriptionKey = "Exploit a king left without pawn cover or safe squares."
        case .attackingF2F7:    descriptionKey = "Target the weak f2/f7 pawn early in the game."
        case .operaMate:        descriptionKey = "A classic back-rank mate with the king pinned by a bishop."
        case .pillsburysMate:   descriptionKey = "A knight-and-rook checkmate pattern on the back rank."
        case .pawnEndgame:      descriptionKey = "Convert a pure pawn ending with precise technique."
        case .rookEndgame:      descriptionKey = "Master rook endings, the most common type of endgame."
        case .bishopEndgame:    descriptionKey = "Navigate an endgame decided by bishops."
        case .knightEndgame:    descriptionKey = "Navigate an endgame decided by knights."
        case .queenEndgame:     descriptionKey = "Navigate an endgame decided by queens."
        case .queenRookEndgame: descriptionKey = "Coordinate queen and rook in a heavy-piece endgame."
        case .otherEndgame:     descriptionKey = "Endgame puzzles that don't fit a more specific pattern below."
        case .opening:          descriptionKey = "Seize the initiative in the opening phase."
        case .otherMiddlegame:  descriptionKey = "Middlegame puzzles that don't fit a more specific pattern below."
        case .favorites:        descriptionKey = "Puzzles you've marked as favorites."
        }
        return String(localized: String.LocalizationValue(descriptionKey))
    }

    /// Categories shown in the Home grid (curated subset)
    static var featured: [PuzzleTheme] {
        [.mateIn1, .mateIn2, .mateIn3, .mateIn4, .fork, .pin, .sacrifice, .backRankMate]
    }

    /// All browsable categories (excludes .favorites which has its own tab)
    static var browsable: [PuzzleTheme] {
        allCases.filter { $0 != .favorites }
    }

    /// Lichess tags recognized as a specific motif — every category except the
    /// three game-phase tags and their "Other ___" catch-alls. Used to decide
    /// which endgame/middlegame puzzles fall into Other Endgame / Other
    /// Middlegame rather than a more specific category.
    static var specificTacticalKeys: Set<String> {
        let excluded: Set<PuzzleTheme> = [.opening, .otherEndgame, .otherMiddlegame, .favorites]
        return Set(allCases.filter { !excluded.contains($0) }.map(\.lichessKey))
    }

    /// Categories fully accessible without a premium subscription.
    /// Everything else requires premium (hard paywall).
    var isPremium: Bool {
        switch self {
        case .mateIn1, .favorites:
            return false
        default:
            return true
        }
    }
}

// MARK: - Raw puzzle tag localization

extension String {

    /// Localized, human-readable name for a raw puzzle theme tag (as found in
    /// `Puzzle.themes`). Puzzle data carries many more tags than the curated
    /// `PuzzleTheme` cases shown in the UI's category grid, so tags that don't
    /// map to a case fall back to `Self.rawThemeTagDisplayNames` below.
    var localizedPuzzleThemeName: String {
        if let theme = PuzzleTheme(lichessKey: self) {
            return theme.localizedName
        }
        let key = Self.rawThemeTagDisplayNames[self] ?? camelCaseToWords()
        return String(localized: String.LocalizationValue(key))
    }

    /// English display names for puzzle tags that have no corresponding
    /// `PuzzleTheme` case. Keep in sync with the tag vocabulary in puzzles.json.
    private static let rawThemeTagDisplayNames: [String: String] = [
        "advantage":       "Advantage",
        "crushing":        "Crushing",
        "equality":        "Equality",
        "master":          "Master Game",
        "masterVsMaster":  "Master vs Master",
        "superGM":         "Super GM",
        "short":           "Short",
        "long":            "Long",
        "veryLong":        "Very Long",
        "oneMove":         "One Move",
        "castling":        "Castling",
        "enPassant":       "En Passant",
        "interference":    "Interference",
        "collinearMove":   "Collinear Move",
        "underPromotion":  "Underpromotion",
        "mate":            "Checkmate",
        "hookMate":        "Hook Mate",
        "anastasiaMate":   "Anastasia's Mate",
        "arabianMate":     "Arabian Mate",
        "balestraMate":    "Balestra Mate",
        "blindSwineMate":  "Blind Swine Mate",
        "bodenMate":       "Boden's Mate",
        "cornerMate":      "Corner Mate",
        "doubleBishopMate": "Double Bishop Mate",
        "dovetailMate":    "Dovetail Mate",
        "epauletteMate":   "Epaulette Mate",
        "killBoxMate":     "Kill Box Mate",
        "morphysMate":     "Morphy's Mate",
        "smotheredMate":   "Smothered Mate",
        "swallowstailMate": "Swallow's Tail Mate",
        "triangleMate":    "Triangle Mate",
        "vukovicMate":     "Vukovic Mate",
        "endgame":         "Endgame",
        "middlegame":      "Middlegame",
        "xRayAttack":      "X-Ray Attack",
    ]
}
