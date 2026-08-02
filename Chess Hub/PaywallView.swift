import SwiftUI
import StoreKit

// MARK: - Paywall View

struct PaywallView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(SubscriptionManager.self) private var subs

    @State private var selectedProductID: String = PremiumProductID.yearly.rawValue
    @State private var showRestoreFailed = false
    @State private var appeared = false

    private let privacyURL = URL(string: "https://sebastianstrus.com/documents/chess-hub/privacy-policy.html")!
    private let termsURL   = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula")!

    var body: some View {
        ZStack {
            backgroundGradient.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: DS.Spacing.xl) {
                    header
                    features
                    productList
                    ctaSection
                    legalLinks
                    Spacer(minLength: DS.Spacing.xl)
                }
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.top, DS.Spacing.md)
            }

            closeButton
        }
        .preferredColorScheme(.dark)
        .task {
            if subs.products.isEmpty { await subs.loadProducts() }
            await subs.refreshTrialEligibility()
        }
        .onChange(of: subs.isPremium) { _, newValue in
            if newValue { dismiss() }
        }
        .alert(String(localized: "Nothing to Restore"), isPresented: $showRestoreFailed) {
            Button(String(localized: "OK"), role: .cancel) { }
        } message: {
            Text(String(localized: "No active premium purchases were found on your Apple ID."))
        }
    }

    // MARK: Background

    private var backgroundGradient: some View {
        ZStack {
            LinearGradient(
                colors: [
                    DS.Colors.background,
                    Color(hex: "#141018"),
                    DS.Colors.background
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            ChessBoardPattern().opacity(0.03)
        }
    }

    // MARK: Close Button

    private var closeButton: some View {
        VStack {
            HStack {
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(DS.Colors.textSecondary)
                        .frame(width: 32, height: 32)
                        .background(DS.Colors.surfaceElevated.opacity(0.8))
                        .clipShape(Circle())
                        .overlay(Circle().strokeBorder(DS.Colors.border, lineWidth: 1))
                }
                .padding(.top, DS.Spacing.md)
                .padding(.trailing, DS.Spacing.md)
            }
            Spacer()
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(spacing: DS.Spacing.md) {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [DS.Colors.gold.opacity(0.35), .clear],
                            center: .center,
                            startRadius: 0,
                            endRadius: 80
                        )
                    )
                    .frame(width: 160, height: 160)
                Circle()
                    .fill(DS.Colors.gold.opacity(0.12))
                    .frame(width: 96, height: 96)
                    .overlay(Circle().strokeBorder(DS.Colors.gold.opacity(0.4), lineWidth: 1))
                Image(systemName: "crown.fill")
                    .font(.system(size: 42))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [DS.Colors.goldLight, DS.Colors.gold],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .shadow(color: DS.Colors.gold.opacity(0.6), radius: 12)
            }

            VStack(spacing: DS.Spacing.xs) {
                Text(String(localized: "Chess Hub Premium"))
                    .font(.system(size: 32, weight: .bold, design: .serif))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [DS.Colors.textPrimary, DS.Colors.goldLight],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Text(String(localized: "Unlock every tactic. Master every endgame."))
                    .font(.system(size: 15))
                    .foregroundColor(DS.Colors.textSecondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.top, DS.Spacing.xl)
        .opacity(appeared ? 1 : 0)
        .offset(y: appeared ? 0 : 10)
        .onAppear {
            withAnimation(.easeOut(duration: 0.6)) { appeared = true }
        }
    }

    // MARK: Features

    private var features: some View {
        VStack(spacing: DS.Spacing.sm) {
            FeatureRow(
                icon: "square.grid.2x2.fill",
                title: String(localized: "All 13 Puzzle Categories"),
                subtitle: String(localized: "Mates, forks, pins, sacrifices and more.")
            )
            FeatureRow(
                icon: "bolt.fill",
                title: String(localized: "Unlimited Puzzle Rush"),
                subtitle: String(localized: "Beat your high score, again and again.")
            )
            FeatureRow(
                icon: "magnifyingglass",
                title: String(localized: "Find Puzzles by ID"),
                subtitle: String(localized: "Jump straight to any puzzle.")
            )
            FeatureRow(
                icon: "heart.fill",
                title: String(localized: "Unlimited Favorites"),
                subtitle: String(localized: "Save any puzzle for later.")
            )
        }
    }

    // MARK: Product List

    private var productList: some View {
        VStack(spacing: DS.Spacing.sm) {
            if let monthly = subs.monthlyProduct {
                ProductOptionCard(
                    product: monthly,
                    isSelected: selectedProductID == monthly.id,
                    isBestValue: false,
                    trialLabel: subs.showTrialLabel(for: monthly) ? String(localized: "7-DAY FREE TRIAL") : nil,
                    periodLabel: String(localized: "PER MONTH")
                ) {
                    selectedProductID = monthly.id
                }
            }
            if let yearly = subs.yearlyProduct {
                ProductOptionCard(
                    product: yearly,
                    isSelected: selectedProductID == yearly.id,
                    isBestValue: true,
                    trialLabel: subs.showTrialLabel(for: yearly) ? String(localized: "7-DAY FREE TRIAL") : nil,
                    periodLabel: String(localized: "PER YEAR")
                ) {
                    selectedProductID = yearly.id
                }
            }
            if let lifetime = subs.lifetimeProduct {
                ProductOptionCard(
                    product: lifetime,
                    isSelected: selectedProductID == lifetime.id,
                    isBestValue: false,
                    trialLabel: nil,
                    periodLabel: String(localized: "LIFETIME")
                ) {
                    selectedProductID = lifetime.id
                }
            }

            if subs.products.isEmpty && subs.loadError == nil {
                HStack(spacing: DS.Spacing.sm) {
                    ProgressView().tint(DS.Colors.gold)
                    Text(String(localized: "Loading products…"))
                        .font(.system(size: 13))
                        .foregroundColor(DS.Colors.textTertiary)
                }
                .padding(.vertical, DS.Spacing.md)
            }
        }
    }

    // MARK: CTA

    private var ctaSection: some View {
        VStack(spacing: DS.Spacing.sm) {
            Button {
                Task { await purchaseSelected() }
            } label: {
                ZStack {
                    RoundedRectangle(cornerRadius: DS.Radius.md)
                        .fill(
                            LinearGradient(
                                colors: [DS.Colors.goldLight, DS.Colors.gold, DS.Colors.goldDark],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .shadow(color: DS.Colors.gold.opacity(0.4), radius: 16, x: 0, y: 6)

                    if subs.purchaseInProgress {
                        ProgressView().tint(DS.Colors.background)
                    } else {
                        Text(ctaText)
                            .font(.system(size: 17, weight: .bold))
                            .foregroundColor(DS.Colors.background)
                    }
                }
                .frame(height: 56)
            }
            .disabled(subs.purchaseInProgress || currentProduct == nil)
            .opacity(currentProduct == nil ? 0.6 : 1)

            Text(footerNote)
                .font(.system(size: 11))
                .foregroundColor(DS.Colors.textTertiary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, DS.Spacing.md)
        }
    }

    private var currentProduct: Product? {
        subs.products.first { $0.id == selectedProductID }
    }

    private var ctaText: String {
        guard let product = currentProduct else {
            return String(localized: "Continue")
        }
        if subs.showTrialLabel(for: product) {
            return String(localized: "Start 7-Day Free Trial")
        }
        return String(localized: "Continue")
    }

    private var footerNote: String {
        guard let product = currentProduct else { return "" }
        if PremiumProductID.subscriptions.contains(product.id) {
            if subs.showTrialLabel(for: product) {
                return String(localized: "7 days free, then \(product.displayPrice). Auto-renews. Cancel anytime in Settings.")
            } else {
                return String(localized: "\(product.displayPrice). Auto-renews. Cancel anytime in Settings.")
            }
        }
        return String(localized: "One-time purchase. No recurring fees.")
    }

    private func purchaseSelected() async {
        guard let product = currentProduct else { return }
        _ = await subs.purchase(product)
    }

    // MARK: Legal & Restore

    private var legalLinks: some View {
        VStack(spacing: DS.Spacing.md) {
            Button {
                Task {
                    await subs.restore()
                    if !subs.isPremium {
                        showRestoreFailed = true
                    }
                }
            } label: {
                Text(String(localized: "Restore Purchases"))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(DS.Colors.gold)
                    .underline()
            }

            HStack(spacing: DS.Spacing.md) {
                Link(destination: privacyURL) {
                    Text(String(localized: "Privacy Policy"))
                        .font(.system(size: 12))
                        .foregroundColor(DS.Colors.textTertiary)
                        .underline()
                }
                Text("·")
                    .foregroundColor(DS.Colors.textTertiary)
                Link(destination: termsURL) {
                    Text(String(localized: "Terms of Use"))
                        .font(.system(size: 12))
                        .foregroundColor(DS.Colors.textTertiary)
                        .underline()
                }
            }
        }
        .padding(.top, DS.Spacing.sm)
    }
}

// MARK: - Feature Row

private struct FeatureRow: View {
    let icon: String
    let title: String
    let subtitle: String

    var body: some View {
        HStack(spacing: DS.Spacing.md) {
            ZStack {
                RoundedRectangle(cornerRadius: DS.Radius.sm)
                    .fill(DS.Colors.gold.opacity(0.15))
                    .frame(width: 40, height: 40)
                    .overlay(
                        RoundedRectangle(cornerRadius: DS.Radius.sm)
                            .strokeBorder(DS.Colors.gold.opacity(0.3), lineWidth: 1)
                    )
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(DS.Colors.gold)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(DS.Colors.textPrimary)
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundColor(DS.Colors.textSecondary)
                    .lineLimit(2)
            }
            Spacer()
        }
        .padding(.horizontal, DS.Spacing.md)
        .padding(.vertical, DS.Spacing.sm)
        .background(DS.Colors.surfaceElevated.opacity(0.5))
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
        .overlay(
            RoundedRectangle(cornerRadius: DS.Radius.md)
                .strokeBorder(DS.Colors.border.opacity(0.6), lineWidth: 1)
        )
    }
}

// MARK: - Product Option Card

private struct ProductOptionCard: View {
    let product: Product
    let isSelected: Bool
    let isBestValue: Bool
    let trialLabel: String?
    let periodLabel: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: DS.Spacing.md) {
                ZStack {
                    Circle()
                        .strokeBorder(isSelected ? DS.Colors.gold : DS.Colors.border, lineWidth: 2)
                        .frame(width: 22, height: 22)
                    if isSelected {
                        Circle()
                            .fill(DS.Colors.gold)
                            .frame(width: 12, height: 12)
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: DS.Spacing.sm) {
                        Text(product.displayName)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(DS.Colors.textPrimary)
                        if let trialLabel {
                            Text(trialLabel)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(DS.Colors.success)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(DS.Colors.success.opacity(0.15))
                                .clipShape(Capsule())
                                .overlay(Capsule().strokeBorder(DS.Colors.success.opacity(0.4), lineWidth: 1))
                        }
                    }
                    Text(periodDescription)
                        .font(.system(size: 12))
                        .foregroundColor(DS.Colors.textTertiary)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text(product.displayPrice)
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundColor(DS.Colors.textPrimary)
                    Text(periodLabel)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(DS.Colors.textTertiary)
                        .tracking(0.5)
                }
            }
            .padding(DS.Spacing.md)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: DS.Radius.lg)
                        .fill(DS.Colors.surfaceElevated)
                    if isSelected {
                        RoundedRectangle(cornerRadius: DS.Radius.lg)
                            .fill(
                                LinearGradient(
                                    colors: [DS.Colors.gold.opacity(0.10), DS.Colors.gold.opacity(0.02)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    }
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.lg))
            .overlay(
                RoundedRectangle(cornerRadius: DS.Radius.lg)
                    .strokeBorder(
                        isSelected ? DS.Colors.gold : DS.Colors.border,
                        lineWidth: isSelected ? 1.5 : 1
                    )
            )
            .overlay(alignment: .topTrailing) {
                if isBestValue {
                    Text(String(localized: "BEST VALUE"))
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(DS.Colors.background)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            LinearGradient(
                                colors: [DS.Colors.goldLight, DS.Colors.gold],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .clipShape(Capsule())
                        .tracking(0.8)
                        .offset(x: -DS.Spacing.md, y: -8)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var periodDescription: String {
        if product.type == .nonConsumable {
            return String(localized: "One-time purchase")
        }
        guard let subscription = product.subscription else { return "" }
        switch subscription.subscriptionPeriod.unit {
        case .month: return String(localized: "Billed monthly")
        case .year:  return String(localized: "Billed yearly")
        default:     return ""
        }
    }
}
