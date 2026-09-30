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

    // Tactical motifs
    case fork           = "Fork"
    case pin            = "Pin"
    case skewer         = "Skewer"
    case discoveredAttack = "Discovered Attack"
    case sacrifice      = "Sacrifice"
    case backRankMate   = "Back Rank Mate"
    case hangingPiece   = "Hanging Piece"
    case deflection     = "Deflection"
    case endgame        = "Endgame"

    // Game phase
    case opening        = "Opening"
    case middlegame     = "Middlegame"

    // Special
    case favorites      = "Favorites"

    var id: String { rawValue }
    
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
        case .fork:             return "fork"
        case .pin:              return "pin"
        case .skewer:           return "skewer"
        case .discoveredAttack: return "discoveredAttack"
        case .sacrifice:        return "sacrifice"
        case .backRankMate:     return "backRankMate"
        case .hangingPiece:     return "hangingPiece"
        case .deflection:       return "deflection"
        case .endgame:          return "endgame"
        case .opening:          return "opening"
        case .middlegame:       return "middlegame"
        case .favorites:        return ""
        }
    }

    var icon: String {
        switch self {
        case .mateIn1:          return "bolt.fill"
        case .mateIn2:          return "2.circle.fill"
        case .mateIn3:          return "3.circle.fill"
        case .mateIn4:          return "4.circle.fill"
        case .fork:             return "arrow.triangle.branch"
        case .pin:              return "pin.fill"
        case .skewer:           return "arrow.right.to.line"
        case .discoveredAttack: return "eye.fill"
        case .sacrifice:        return "flame.fill"
        case .backRankMate:     return "arrow.down.to.line"
        case .hangingPiece:     return "exclamationmark.triangle.fill"
        case .deflection:       return "arrow.uturn.right"
        case .endgame:          return "flag.fill"
        case .opening:          return "book.fill"
        case .middlegame:       return "square.grid.3x3.fill"
        case .favorites:        return "heart.fill"
        }
    }

    var gradient: [Color] {
        switch self {
        case .mateIn1:          return [Color(hex: "#E8C96A"), Color(hex: "#8A6830")]
        case .mateIn2:          return [Color(hex: "#D4A853"), Color(hex: "#8A6020")]
        case .mateIn3:          return [Color(hex: "#A0B8D0"), Color(hex: "#5A7A9A")]
        case .mateIn4:          return [Color(hex: "#9A8FC0"), Color(hex: "#5A4A8A")]
        case .fork:             return [Color(hex: "#7EC88A"), Color(hex: "#3A7A48")]
        case .pin:              return [Color(hex: "#E09060"), Color(hex: "#904020")]
        case .skewer:           return [Color(hex: "#60B0D0"), Color(hex: "#2A6888")]
        case .discoveredAttack: return [Color(hex: "#D080C0"), Color(hex: "#804080")]
        case .sacrifice:        return [Color(hex: "#E06060"), Color(hex: "#902020")]
        case .backRankMate:     return [Color(hex: "#C0D070"), Color(hex: "#708030")]
        case .hangingPiece:     return [Color(hex: "#E0A040"), Color(hex: "#906000")]
        case .deflection:       return [Color(hex: "#80C0B0"), Color(hex: "#307868")]
        case .endgame:          return [Color(hex: "#90A8C0"), Color(hex: "#486078")]
        case .opening:          return [Color(hex: "#D9B382"), Color(hex: "#8F6B3A")]
        case .middlegame:       return [Color(hex: "#8E97C9"), Color(hex: "#454E8A")]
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
        case .backRankMate:     difficultyKey = "Beginner"
        case .hangingPiece:     difficultyKey = "Beginner"
        case .fork:             difficultyKey = "Intermediate"
        case .pin:              difficultyKey = "Intermediate"
        case .deflection:       difficultyKey = "Intermediate"
        case .sacrifice:        difficultyKey = "Advanced"
        case .skewer:           difficultyKey = "Advanced"
        case .discoveredAttack: difficultyKey = "Advanced"
        case .endgame:          difficultyKey = "Variable"
        case .opening:          difficultyKey = "Variable"
        case .middlegame:       difficultyKey = "Variable"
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
        case .fork:             descriptionKey = "Attack two pieces simultaneously with one move."
        case .pin:              descriptionKey = "Restrict a piece that shields a more valuable one."
        case .skewer:           descriptionKey = "Attack a valuable piece forcing it to expose another."
        case .discoveredAttack: descriptionKey = "Unmask a hidden attack by moving a blocking piece."
        case .sacrifice:        descriptionKey = "Give up material to gain a decisive advantage."
        case .backRankMate:     descriptionKey = "Exploit a king trapped on the back rank."
        case .hangingPiece:     descriptionKey = "Capture an undefended piece."
        case .deflection:       descriptionKey = "Lure a defending piece away from its duty."
        case .endgame:          descriptionKey = "Convert a technical advantage in the endgame."
        case .opening:          descriptionKey = "Seize the initiative in the opening phase."
        case .middlegame:       descriptionKey = "Navigate tactical complications in the middlegame."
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
