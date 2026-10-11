import Foundation
import Observation

// MARK: - App Language

enum AppLanguage: String, CaseIterable, Identifiable, Codable {
    case english
    case german
    case spanish
    case french
    case italian
    case japanese
    case norwegian
    case polish
    case portugueseBrazil
    case swedish
    case ukrainian

    var id: String { rawValue }

    /// Matches the `.lproj` / String Catalog locale identifier for this language.
    var code: String {
        switch self {
        case .english: return "en"
        case .german: return "de"
        case .spanish: return "es"
        case .french: return "fr"
        case .italian: return "it"
        case .japanese: return "ja"
        case .norwegian: return "nb"
        case .polish: return "pl"
        case .portugueseBrazil: return "pt-BR"
        case .swedish: return "sv"
        case .ukrainian: return "uk"
        }
    }

    /// Locale identifier used by SwiftUI for formatting.
    var locale: String { code }

    var flag: String {
        switch self {
        case .english: return "🇬🇧"
        case .german: return "🇩🇪"
        case .spanish: return "🇪🇸"
        case .french: return "🇫🇷"
        case .italian: return "🇮🇹"
        case .japanese: return "🇯🇵"
        case .norwegian: return "🇳🇴"
        case .polish: return "🇵🇱"
        case .portugueseBrazil: return "🇧🇷"
        case .swedish: return "🇸🇪"
        case .ukrainian: return "🇺🇦"
        }
    }

    var displayName: String {
        switch self {
        case .english: return "English"
        case .german: return "Deutsch"
        case .spanish: return "Español"
        case .french: return "Français"
        case .italian: return "Italiano"
        case .japanese: return "日本語"
        case .norwegian: return "Norsk Bokmål"
        case .polish: return "Polski"
        case .portugueseBrazil: return "Português (Brasil)"
        case .swedish: return "Svenska"
        case .ukrainian: return "Українська"
        }
    }
}

// MARK: - Language Manager

/// Lets the user pick the app's interface language from within the app,
/// without relying on the system Settings app or a relaunch.
@Observable
@MainActor
final class LanguageManager {
    static let shared = LanguageManager()

    private let languageKey = "chesshub.language"

    var language: AppLanguage {
        didSet {
            UserDefaults.standard.set(language.rawValue, forKey: languageKey)
            SharedStorage.writeLanguageCode(language.code)
            SharedStorage.reloadWidgetTimelines()
        }
    }

    /// Locale injected into the SwiftUI environment for date/number formatting
    /// and system control labels.
    var interfaceLocale: Locale {
        Locale(identifier: language.locale)
    }

    /// The `.lproj` bundle matching the selected language. `String(localized:)`
    /// and `Text(_:)` resolve their locale once per process and ignore later
    /// changes to `Locale.preferredLanguages`/`AppleLanguages`, so switching
    /// languages live requires passing this bundle explicitly to every lookup
    /// (see `L(_:)` below) instead of relying on the system's default bundle.
    var bundle: Bundle {
        Bundle.main.path(forResource: language.code, ofType: "lproj").flatMap(Bundle.init(path:)) ?? .main
    }

    init() {
        let stored = UserDefaults.standard.string(forKey: languageKey)
        self.language = stored.flatMap { AppLanguage(rawValue: $0) } ?? LanguageManager.detectedLanguage()
        // Keep the App Group in sync even when the language didn't change
        // this launch, so the widget has a value to read from first boot.
        SharedStorage.writeLanguageCode(language.code)
    }

    private static func detectedLanguage() -> AppLanguage {
        let preferred = Locale.preferredLanguages.first ?? "en"
        let normalized = preferred.lowercased()
        if normalized.hasPrefix("pt") { return .portugueseBrazil }
        for language in AppLanguage.allCases where normalized.hasPrefix(language.code.lowercased()) {
            return language
        }
        return .english
    }
}

/// Looks up a localized string using the app's selected interface language.
/// Replaces `String(localized:)` throughout the app so language switches take
/// effect immediately, instead of using the system's cached preferred locale.
@MainActor
func L(_ key: String.LocalizationValue) -> String {
    String(localized: key, bundle: LanguageManager.shared.bundle, locale: LanguageManager.shared.interfaceLocale)
}

@MainActor
func L(_ key: StaticString, defaultValue: String.LocalizationValue) -> String {
    String(localized: key, defaultValue: defaultValue, bundle: LanguageManager.shared.bundle, locale: LanguageManager.shared.interfaceLocale)
}
