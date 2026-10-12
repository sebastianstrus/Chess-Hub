import SwiftUI

// MARK: - Design System

enum DS {

    // MARK: Colors
    enum Colors {
        static let background       = Color(hex: "#0A0A0C")
        static let surface          = Color(hex: "#111116")
        static let surfaceElevated  = Color(hex: "#18181F")
        static let border           = Color(hex: "#2A2A35")
        static let borderSubtle     = Color(hex: "#1E1E28")

        static let gold             = Color(hex: "#C9A84C")
        static let goldLight        = Color(hex: "#E8C96A")
        static let goldDark         = Color(hex: "#8A6830")

        static let textPrimary      = Color(hex: "#F0EDE8")
        static let textSecondary    = Color(hex: "#8A8790")
        static let textTertiary     = Color(hex: "#555260")

        static let accent           = Color(hex: "#C9A84C")
        static let danger           = Color(hex: "#D05060")
        static let success          = Color(hex: "#50A870")

        static let pieceLight       = Color(hex: "#F0D9B5")
        static let pieceDark        = Color(hex: "#B58863")

        static let gradientTop      = Color(hex: "#0A0A0C")
        static let gradientBottom   = Color(hex: "#12121A")
    }

    // MARK: Board Themes
    enum BoardTheme: String, CaseIterable, Identifiable {
        case classic
        case wood
        case walnut
        case blue
        case tournament
        case midnight
        
        var id: String { rawValue }
        
        var displayName: LocalizedStringKey {
            switch self {
            case .classic:    return "board_theme_classic"
            case .wood:       return "board_theme_wood"
            case .walnut:     return "board_theme_walnut"
            case .blue:       return "board_theme_blue"
            case .tournament: return "board_theme_tournament"
            case .midnight:   return "board_theme_midnight"
            }
        }
        
        var lightSquare: Color {
            switch self {
            case .classic:    return Color(hex: "#EEEED2")
            case .wood:       return Color(hex: "#F0D9B5")
            case .walnut:     return Color(hex: "#DCC7A1")
            case .blue:       return Color(hex: "#D9E2EA")
            case .tournament: return Color(hex: "#E8E5D0")
            case .midnight:   return Color(hex: "#CBD5E1")
            }
        }

        var darkSquare: Color {
            switch self {
            case .classic:    return Color(hex: "#769656")
            case .wood:       return Color(hex: "#B58863")
            case .walnut:     return Color(hex: "#8B6B4A")
            case .blue:       return Color(hex: "#6B8EAD")
            case .tournament: return Color(hex: "#5B7653")
            case .midnight:   return Color(hex: "#4A5568")
            }
        }
    }

    // MARK: Piece Sets
    enum PieceSet: String, CaseIterable, Identifiable {
        case cburnett
        case merida
        case kosal
        case kaneo
        case chessnut
        case celtic
        case fantasy
        case rhosgfx

        var id: String { rawValue }

        var displayName: LocalizedStringKey {
            switch self {
            case .cburnett: return "piece_set_cburnett"
            case .merida:   return "piece_set_merida"
            case .kosal:    return "piece_set_kosal"
            case .kaneo:    return "piece_set_kaneo"
            case .chessnut: return "piece_set_chessnut"
            case .celtic:   return "piece_set_celtic"
            case .fantasy:  return "piece_set_fantasy"
            case .rhosgfx:  return "piece_set_rhosgfx"
            }
        }

        // Returns the asset name for a piece in this set, e.g. "cburnett/wK".
        // Assets are organized in namespaced subfolders under Pieces/.
        func assetName(colorChar: String, typeChar: String) -> String {
            "\(rawValue)/\(colorChar)\(typeChar)"
        }
    }

    // MARK: Typography
    enum Typography {
        // Use SF Pro Display for headers, SF Pro Text for body
        static func displayLarge(_ text: String) -> some View {
            Text(text)
                .font(.system(size: 42, weight: .bold, design: .serif))
                .foregroundColor(DS.Colors.textPrimary)
        }

        static func displayMedium(_ text: String) -> some View {
            Text(text)
                .font(.system(size: 28, weight: .semibold, design: .serif))
                .foregroundColor(DS.Colors.textPrimary)
        }

        static func titleLarge(_ text: String) -> some View {
            Text(text)
                .font(.system(size: 22, weight: .semibold, design: .default))
                .foregroundColor(DS.Colors.textPrimary)
        }

        static func titleMedium(_ text: String) -> some View {
            Text(text)
                .font(.system(size: 17, weight: .semibold, design: .default))
                .foregroundColor(DS.Colors.textPrimary)
        }

        static func body(_ text: String) -> some View {
            Text(text)
                .font(.system(size: 15, weight: .regular, design: .default))
                .foregroundColor(DS.Colors.textSecondary)
        }

        static func caption(_ text: String) -> some View {
            Text(text)
                .font(.system(size: 12, weight: .medium, design: .default))
                .foregroundColor(DS.Colors.textTertiary)
        }
    }

    // MARK: Spacing
    enum Spacing {
        static let xs:   CGFloat = 4
        static let sm:   CGFloat = 8
        static let md:   CGFloat = 16
        static let lg:   CGFloat = 24
        static let xl:   CGFloat = 32
        static let xxl:  CGFloat = 48
        static let xxxl: CGFloat = 64
    }

    // MARK: Radius
    enum Radius {
        static let sm:   CGFloat = 8
        static let md:   CGFloat = 12
        static let lg:   CGFloat = 16
        static let xl:   CGFloat = 24
        static let xxl:   CGFloat = 28
        static let full: CGFloat = 100
    }

    // MARK: Shadows
    enum Shadow {
        static let gold = SwiftUI.Color(hex: "#C9A84C").opacity(0.25)
        static let dark = SwiftUI.Color.black.opacity(0.5)
    }
}

// MARK: - View Modifiers

struct GoldBorderModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .overlay(
                RoundedRectangle(cornerRadius: DS.Radius.lg)
                    .strokeBorder(
                        LinearGradient(
                            colors: [DS.Colors.goldLight.opacity(0.6), DS.Colors.goldDark.opacity(0.2)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
    }
}

struct SurfaceModifier: ViewModifier {
    var cornerRadius: CGFloat = DS.Radius.lg
    func body(content: Content) -> some View {
        content
            .background(DS.Colors.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
            .modifier(GoldBorderModifier())
    }
}

extension View {
    func goldBorder() -> some View { modifier(GoldBorderModifier()) }
    func surfaceStyle(cornerRadius: CGFloat = DS.Radius.lg) -> some View { modifier(SurfaceModifier(cornerRadius: cornerRadius)) }
    func disableSwipeBack() -> some View { background(SwipeBackDisabler()) }

    /// Hides the enclosing tab bar while this view is on screen, animated in
    /// sync with the push/pop transition. `.toolbar(.hidden, for: .tabBar)`
    /// doesn't animate on iPad, so this drives `UITabBarController` directly.
    func hidesTabBarAnimated() -> some View { background(TabBarHider()) }
}

// MARK: - Swipe Back Disabler

struct SwipeBackDisabler: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIViewController {
        SwipeBackDisablerController()
    }
    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}
}

private final class SwipeBackDisablerController: UIViewController {
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.interactivePopGestureRecognizer?.isEnabled = false
    }
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        navigationController?.interactivePopGestureRecognizer?.isEnabled = true
    }
}

// MARK: - Animated Tab Bar Hider

private struct TabBarHider: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIViewController {
        TabBarHiderController()
    }
    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}
}

private final class TabBarHiderController: UIViewController {
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        tabBarController?.setTabBarHidden(true, animated: animated)
    }
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        tabBarController?.setTabBarHidden(false, animated: animated)
    }
}
