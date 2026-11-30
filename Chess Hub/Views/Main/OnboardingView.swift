import SwiftUI

// MARK: - Onboarding Page Model

struct OnboardingPage: Identifiable {
    let id = UUID()
    let piece: String
    let title: String
    let subtitle: String
    let description: String
    let accentColor: Color
    let features: [String]
}

// MARK: - Onboarding View

struct OnboardingView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var currentPage = 0
    @State private var dragOffset: CGFloat = 0
    @State private var isAnimating = false

    let pages: [OnboardingPage] = [
        OnboardingPage(
            piece: "♔",
            title: L( "Welcome to\nChess Hub"),
            subtitle: L( "Your Tactical Training Ground"),
            description: L( "Sharpen your chess mind with hundreds of carefully curated puzzles across all skill levels."),
            accentColor: DS.Colors.gold,
            features: [L( "100K+ puzzles"), L( "5 difficulty categories"), L( "Track your progress")]
        ),
        OnboardingPage(
            piece: "♞",
            title: L( "Train Like\na Grandmaster"),
            subtitle: L( "Structured Puzzle Categories"),
            description: L( "From instant mate-in-one shots to complex four-move combinations. Every puzzle teaches you a new pattern."),
            accentColor: Color(hex: "#A0B8D0"),
            features: [L( "Mate in 1–4 challenges"), L( "Time attack: 3 min"), L( "Step-by-step solutions")]
        ),
        OnboardingPage(
            piece: "♛",
            title: L( "Build Your\nFavorites"),
            subtitle: L( "Save & Revisit Anytime"),
            description: L( "Heart the puzzles you love most. Return to difficult positions until you've truly mastered them."),
            accentColor: Color(hex: "#E07080"),
            features: [L( "Save favorites"), L( "Quick access collection"), L( "Never lose a puzzle")]
        )
    ]

    var body: some View {
        GeometryReader { geometry in
            // iPhone SE (2nd/3rd gen) and other 4.7" devices report ~667pt of
            // height, well below every current non-SE device (812pt+). Use
            // that gap to shrink the layout only on those small screens.
            let isCompact = geometry.size.height < 700

            ZStack {
                DS.Colors.background.ignoresSafeArea()
                ChessBoardPattern()
                    .opacity(0.04)
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    // Skip button
                    HStack {
                        Spacer()
                        Button(action: complete) {
                            Text(L( "Skip"))
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(DS.Colors.textTertiary)
                                .padding(.horizontal, DS.Spacing.md)
                                .padding(.vertical, DS.Spacing.sm)
                                .background(DS.Colors.surfaceElevated)
                                .clipShape(Capsule())
                                .overlay(Capsule().strokeBorder(DS.Colors.border, lineWidth: 1))
                        }
                        .opacity(currentPage < pages.count - 1 ? 1 : 0)
                    }
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.top, isCompact ? DS.Spacing.sm : DS.Spacing.lg)

                    // Pages
                    TabView(selection: $currentPage) {
                        ForEach(Array(pages.enumerated()), id: \.offset) { index, page in
                            OnboardingPageView(page: page, isCompact: isCompact)
                                .tag(index)
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                    .animation(.spring(response: 0.5, dampingFraction: 0.8), value: currentPage)

                    // Bottom controls
                    VStack(spacing: isCompact ? DS.Spacing.md : DS.Spacing.xl) {
                        // Page indicators
                        HStack(spacing: DS.Spacing.sm) {
                            ForEach(0..<pages.count, id: \.self) { index in
                                Capsule()
                                    .fill(index == currentPage ? pages[currentPage].accentColor : DS.Colors.border)
                                    .frame(width: index == currentPage ? 24 : 8, height: 8)
                                    .animation(.spring(response: 0.4, dampingFraction: 0.7), value: currentPage)
                            }
                        }

                        // CTA Button
                        Button(action: advance) {
                            HStack(spacing: DS.Spacing.sm) {
                                Text(currentPage == pages.count - 1 ? L( "Start Solving") : L( "Continue"))
                                    .font(.system(size: 17, weight: .semibold))
                                    .foregroundColor(DS.Colors.background)

                                Image(systemName: currentPage == pages.count - 1 ? "checkmark" : "arrow.forward")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(DS.Colors.background)
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: isCompact ? 48 : 56)
                            .background(
                                LinearGradient(
                                    colors: [pages[currentPage].accentColor, pages[currentPage].accentColor.opacity(0.7)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.full))
                            .shadow(color: pages[currentPage].accentColor.opacity(0.4), radius: 16, x: 0, y: 6)
                        }
                        .padding(.horizontal, DS.Spacing.lg)
                        .animation(.easeInOut(duration: 0.3), value: currentPage)
                    }
                    .padding(.bottom, isCompact ? DS.Spacing.lg : DS.Spacing.xxl)
                }
            }
        }
    }

    private func advance() {
        withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
            if currentPage < pages.count - 1 {
                currentPage += 1
            } else {
                complete()
            }
        }
    }

    private func complete() {
        appState.hasSeenOnboarding = true
        dismiss()
    }
}

// MARK: - Onboarding Page View

struct OnboardingPageView: View {
    let page: OnboardingPage
    var isCompact: Bool = false
    @State private var appeared = false

    private var ringSize: CGFloat { isCompact ? 120 : 160 }
    private var glowSize: CGFloat { isCompact ? 108 : 144 }
    private var badgeSize: CGFloat { isCompact ? 80 : 104 }
    private var pieceFontSize: CGFloat { isCompact ? 40 : 54 }
    private var titleFontSize: CGFloat { isCompact ? 24 : 34 }
    private var subtitleFontSize: CGFloat { isCompact ? 11 : 13 }
    private var descriptionFontSize: CGFloat { isCompact ? 13 : 15 }
    private var featureFontSize: CGFloat { isCompact ? 13 : 14 }

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            // Piece display
            ZStack {
                // Outer ring
                Circle()
                    .strokeBorder(page.accentColor.opacity(0.15), lineWidth: 1)
                    .frame(width: ringSize, height: ringSize)

                // Inner glow
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [page.accentColor.opacity(0.15), .clear],
                            center: .center,
                            startRadius: 0,
                            endRadius: glowSize / 2.25
                        )
                    )
                    .frame(width: glowSize, height: glowSize)

                // Piece
                ZStack {
                    Circle()
                        .fill(DS.Colors.surfaceElevated)
                        .frame(width: badgeSize, height: badgeSize)
                        .overlay(
                            Circle()
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [page.accentColor.opacity(0.6), page.accentColor.opacity(0.1)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 1.5
                                )
                        )
                        .shadow(color: page.accentColor.opacity(0.3), radius: 24, x: 0, y: 8)

                    Text(page.piece)
                        .font(.system(size: pieceFontSize))
                        .foregroundColor(page.accentColor)
                        .shadow(color: page.accentColor.opacity(0.5), radius: 8)
                }
            }
            .scaleEffect(appeared ? 1 : 0.8)
            .opacity(appeared ? 1 : 0)

            Spacer().frame(height: isCompact ? DS.Spacing.md : DS.Spacing.lg)

            // Text content
            VStack(spacing: isCompact ? DS.Spacing.sm : DS.Spacing.md) {
                Text(page.title)
                    .font(.system(size: titleFontSize, weight: .bold, design: .serif))
                    .foregroundColor(DS.Colors.textPrimary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(isCompact ? 2 : 4)
                    .fixedSize(horizontal: false, vertical: true)

                Text(page.subtitle)
                    .font(.system(size: subtitleFontSize, weight: .semibold))
                    .foregroundColor(page.accentColor)
                    .tracking(2)
                    .textCase(.uppercase)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                Text(page.description)
                    .font(.system(size: descriptionFontSize, weight: .regular))
                    .foregroundColor(DS.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(isCompact ? 3 : 5)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, isCompact ? DS.Spacing.lg : DS.Spacing.xl)
                    .padding(.top, DS.Spacing.xs)
            }
            .offset(y: appeared ? 0 : 20)
            .opacity(appeared ? 1 : 0)

            Spacer().frame(height: isCompact ? DS.Spacing.md : DS.Spacing.lg)

            // Feature pills
            VStack(spacing: isCompact ? DS.Spacing.xs : DS.Spacing.sm) {
                ForEach(Array(page.features.enumerated()), id: \.offset) { index, feature in
                    HStack(spacing: DS.Spacing.sm) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: isCompact ? 14 : 16))
                            .foregroundColor(page.accentColor)

                        Text(feature)
                            .font(.system(size: featureFontSize, weight: .medium))
                            .foregroundColor(DS.Colors.textSecondary)

                        Spacer()
                    }
                    .padding(.horizontal, isCompact ? DS.Spacing.md : DS.Spacing.lg)
                    .padding(.vertical, isCompact ? 6 : 8)
                    .background(DS.Colors.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
                    .overlay(
                        RoundedRectangle(cornerRadius: DS.Radius.md)
                            .strokeBorder(DS.Colors.border, lineWidth: 1)
                    )
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : 10)
                    .animation(.easeOut(duration: 0.4).delay(0.2 + Double(index) * 0.08), value: appeared)
                }
            }
            .padding(.horizontal, DS.Spacing.lg)

            Spacer()
        }
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.8).delay(0.1)) {
                appeared = true
            }
        }
        .onDisappear { appeared = false }
    }
}
