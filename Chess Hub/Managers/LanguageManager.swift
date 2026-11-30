import Foundation
import Observation
import SwiftUI
import UIKit

// MARK: - App Language

enum AppLanguage: String, CaseIterable, Identifiable, Codable {
    case english
    case englishAustralia
    case englishCanada
    case englishUK
    case arabic
    case bangla
    case catalan
    case chineseSimplified
    case chineseTraditional
    case croatian
    case czech
    case danish
    case dutch
    case finnish
    case french
    case frenchCanada
    case german
    case greek
    case gujarati
    case hebrew
    case hindi
    case hungarian
    case indonesian
    case italian
    case japanese
    case kannada
    case korean
    case malay
    case malayalam
    case marathi
    case norwegian
    case odia
    case polish
    case portugueseBrazil
    case portuguesePortugal
    case punjabi
    case romanian
    case russian
    case slovak
    case slovenian
    case spanish
    case spanishMexico
    case swedish
    case tamil
    case telugu
    case thai
    case turkish
    case ukrainian
    case urdu
    case vietnamese

    var id: String { rawValue }

    /// Matches the `.lproj` / String Catalog locale identifier for this language.
    var code: String {
        switch self {
        case .english: return "en"
        case .englishAustralia: return "en-AU"
        case .englishCanada: return "en-CA"
        case .englishUK: return "en-GB"
        case .arabic: return "ar"
        case .bangla: return "bn"
        case .catalan: return "ca"
        case .chineseSimplified: return "zh-Hans"
        case .chineseTraditional: return "zh-Hant"
        case .croatian: return "hr"
        case .czech: return "cs"
        case .danish: return "da"
        case .dutch: return "nl"
        case .finnish: return "fi"
        case .french: return "fr"
        case .frenchCanada: return "fr-CA"
        case .german: return "de"
        case .greek: return "el"
        case .gujarati: return "gu"
        case .hebrew: return "he"
        case .hindi: return "hi"
        case .hungarian: return "hu"
        case .indonesian: return "id"
        case .italian: return "it"
        case .japanese: return "ja"
        case .kannada: return "kn"
        case .korean: return "ko"
        case .malay: return "ms"
        case .malayalam: return "ml"
        case .marathi: return "mr"
        case .norwegian: return "nb"
        case .odia: return "or"
        case .polish: return "pl"
        case .portugueseBrazil: return "pt-BR"
        case .portuguesePortugal: return "pt-PT"
        case .punjabi: return "pa"
        case .romanian: return "ro"
        case .russian: return "ru"
        case .slovak: return "sk"
        case .slovenian: return "sl"
        case .spanish: return "es"
        case .spanishMexico: return "es-MX"
        case .swedish: return "sv"
        case .tamil: return "ta"
        case .telugu: return "te"
        case .thai: return "th"
        case .turkish: return "tr"
        case .ukrainian: return "uk"
        case .urdu: return "ur"
        case .vietnamese: return "vi"
        }
    }

    /// Locale identifier used by SwiftUI for formatting.
    var locale: String { code }

    var flag: String {
        switch self {
        case .english: return "🇺🇸"
        case .englishAustralia: return "🇦🇺"
        case .englishCanada: return "🇨🇦"
        case .englishUK: return "🇬🇧"
        case .arabic: return "🇸🇦"
        case .bangla: return "🇧🇩"
        case .catalan: return "🇦🇩"
        case .chineseSimplified: return "🇨🇳"
        case .chineseTraditional: return "🇹🇼"
        case .croatian: return "🇭🇷"
        case .czech: return "🇨🇿"
        case .danish: return "🇩🇰"
        case .dutch: return "🇳🇱"
        case .finnish: return "🇫🇮"
        case .french: return "🇫🇷"
        case .frenchCanada: return "🇨🇦"
        case .german: return "🇩🇪"
        case .greek: return "🇬🇷"
        case .gujarati: return "🇮🇳"
        case .hebrew: return "🇮🇱"
        case .hindi: return "🇮🇳"
        case .hungarian: return "🇭🇺"
        case .indonesian: return "🇮🇩"
        case .italian: return "🇮🇹"
        case .japanese: return "🇯🇵"
        case .kannada: return "🇮🇳"
        case .korean: return "🇰🇷"
        case .malay: return "🇲🇾"
        case .malayalam: return "🇮🇳"
        case .marathi: return "🇮🇳"
        case .norwegian: return "🇳🇴"
        case .odia: return "🇮🇳"
        case .polish: return "🇵🇱"
        case .portugueseBrazil: return "🇧🇷"
        case .portuguesePortugal: return "🇵🇹"
        case .punjabi: return "🇮🇳"
        case .romanian: return "🇷🇴"
        case .russian: return "🇷🇺"
        case .slovak: return "🇸🇰"
        case .slovenian: return "🇸🇮"
        case .spanish: return "🇪🇸"
        case .spanishMexico: return "🇲🇽"
        case .swedish: return "🇸🇪"
        case .tamil: return "🇮🇳"
        case .telugu: return "🇮🇳"
        case .thai: return "🇹🇭"
        case .turkish: return "🇹🇷"
        case .ukrainian: return "🇺🇦"
        case .urdu: return "🇵🇰"
        case .vietnamese: return "🇻🇳"
        }
    }

    var displayName: String {
        switch self {
        case .english: return "English"
        case .englishAustralia: return "English (Australia)"
        case .englishCanada: return "English (Canada)"
        case .englishUK: return "English (UK)"
        case .arabic: return "العربية"
        case .bangla: return "বাংলা"
        case .catalan: return "Català"
        case .chineseSimplified: return "简体中文"
        case .chineseTraditional: return "繁體中文"
        case .croatian: return "Hrvatski"
        case .czech: return "Čeština"
        case .danish: return "Dansk"
        case .dutch: return "Nederlands"
        case .finnish: return "Suomi"
        case .french: return "Français"
        case .frenchCanada: return "Français (Canada)"
        case .german: return "Deutsch"
        case .greek: return "Ελληνικά"
        case .gujarati: return "ગુજરાતી"
        case .hebrew: return "עברית"
        case .hindi: return "हिन्दी"
        case .hungarian: return "Magyar"
        case .indonesian: return "Bahasa Indonesia"
        case .italian: return "Italiano"
        case .japanese: return "日本語"
        case .kannada: return "ಕನ್ನಡ"
        case .korean: return "한국어"
        case .malay: return "Bahasa Melayu"
        case .malayalam: return "മലയാളം"
        case .marathi: return "मराठी"
        case .norwegian: return "Norsk"
        case .odia: return "ଓଡ଼ିଆ"
        case .polish: return "Polski"
        case .portugueseBrazil: return "Português (Brasil)"
        case .portuguesePortugal: return "Português (Portugal)"
        case .punjabi: return "ਪੰਜਾਬੀ"
        case .romanian: return "Română"
        case .russian: return "Русский"
        case .slovak: return "Slovenčina"
        case .slovenian: return "Slovenščina"
        case .spanish: return "Español (España)"
        case .spanishMexico: return "Español (México)"
        case .swedish: return "Svenska"
        case .tamil: return "தமிழ்"
        case .telugu: return "తెలుగు"
        case .thai: return "ไทย"
        case .turkish: return "Türkçe"
        case .ukrainian: return "Українська"
        case .urdu: return "اردو"
        case .vietnamese: return "Tiếng Việt"
        }
    }

    /// Whether the language is written right-to-left (Arabic, Hebrew, Urdu).
    var isRightToLeft: Bool {
        Locale.Language(identifier: code).characterDirection == .rightToLeft
    }

    /// All languages sorted alphabetically by their native display name,
    /// so the picker list doesn't depend on declaration order above.
    static var sortedCases: [AppLanguage] {
        allCases.sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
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
            LanguageManager.applyUIKitLayoutDirection(for: language)
        }
    }

    /// Layout direction of the selected language. Injected at the root so
    /// Arabic, Hebrew and Urdu mirror the whole interface, and other
    /// languages stay left-to-right even if the system language is RTL.
    var layoutDirection: LayoutDirection {
        language.isRightToLeft ? .rightToLeft : .leftToRight
    }

    /// SwiftUI's `layoutDirection` environment only reaches views in the
    /// main hierarchy. Sheets, full-screen covers, alerts and the UIKit
    /// containers behind `NavigationStack`/`TabView` (back button, swipe-back,
    /// paging) take their direction from UIKit traits instead, which follow
    /// the system language. Override the trait on every window scene so the
    /// whole app follows the in-app language, and mirror UIKit views created
    /// later through the appearance proxy.
    static func applyUIKitLayoutDirection(for language: AppLanguage) {
        let isRTL = language.isRightToLeft
        let attribute: UISemanticContentAttribute = isRTL ? .forceRightToLeft : .forceLeftToRight
        UIView.appearance().semanticContentAttribute = attribute
        UINavigationBar.appearance().semanticContentAttribute = attribute
        UITabBar.appearance().semanticContentAttribute = attribute
        UISearchBar.appearance().semanticContentAttribute = attribute

        let direction: UITraitEnvironmentLayoutDirection = isRTL ? .rightToLeft : .leftToRight
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            scene.traitOverrides.layoutDirection = direction
            for window in scene.windows {
                window.semanticContentAttribute = attribute
                // Changing trait overrides at runtime can make SwiftUI fall
                // back to the window's tint for controls without an explicit
                // color; keep that the app's gold instead of system blue.
                window.tintColor = UIColor(DS.Colors.gold)
            }
        }
    }

    /// Re-applies the direction once window scenes exist (they don't yet
    /// when `LanguageManager` is first created at launch).
    func applyUIKitLayoutDirection() {
        LanguageManager.applyUIKitLayoutDirection(for: language)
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
        LanguageManager.applyUIKitLayoutDirection(for: language)
    }

    private static func detectedLanguage() -> AppLanguage {
        let preferred = Locale.preferredLanguages.first ?? "en"
        let normalized = preferred.lowercased()
        if normalized.hasPrefix("pt") {
            return normalized.hasPrefix("pt-pt") ? .portuguesePortugal : .portugueseBrazil
        }
        // Latin American Spanish (es-MX, es-419, es-US, …) uses the Mexican
        // localization; Spain and plain "es" use the base Spanish one.
        if normalized.hasPrefix("es-") && !normalized.hasPrefix("es-es") {
            return .spanishMexico
        }
        // Prefer the most specific match so e.g. "en-GB" maps to English (UK)
        // and "fr-CA" to French (Canada) rather than the base language.
        let candidates = AppLanguage.allCases.sorted { $0.code.count > $1.code.count }
        for language in candidates {
            let code = language.code.lowercased()
            if normalized == code || normalized.hasPrefix(code + "-") {
                return language
            }
        }
        // Chinese without a script subtag (e.g. "zh-HK", "zh-TW").
        if normalized.hasPrefix("zh") {
            return ["zh-tw", "zh-hk", "zh-mo"].contains(where: normalized.hasPrefix) ? .chineseTraditional : .chineseSimplified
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
