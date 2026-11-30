import Foundation
import Observation
import SwiftUI

// MARK: - App Language

enum AppLanguage: String, CaseIterable, Identifiable {
    case en, de, es, fr, it, ja, nb, pl, sv, uk
    case ptBR = "pt-BR"
    case ar, bn, ca, hr, cs, da, nl, fi, el, gu, he, hi, hu, kn, ko, ms, ml, mr, or, pa, ro, ru, sk, sl, ta, te, th, tr, ur, vi
    case indonesian = "id"
    case zhHans = "zh-Hans"
    case zhHant = "zh-Hant"
    case enAU = "en-AU"
    case enCA = "en-CA"
    case enGB = "en-GB"
    case frCA = "fr-CA"
    case esMX = "es-MX"
    case ptPT = "pt-PT"

    var id: String { rawValue }

    /// Matches the `.lproj` / String Catalog locale identifier for this language.
    var code: String { rawValue }

    var displayName: String {
        switch self {
        case .en: return "English"
        case .de: return "Deutsch"
        case .es: return "Español (España)"
        case .esMX: return "Español (México)"
        case .fr: return "Français"
        case .it: return "Italiano"
        case .ja: return "日本語"
        case .nb: return "Norsk"
        case .pl: return "Polski"
        case .ptBR: return "Português (Brasil)"
        case .ptPT: return "Português (Portugal)"
        case .sv: return "Svenska"
        case .uk: return "Українська"
        case .ar: return "العربية"
        case .bn: return "বাংলা"
        case .ca: return "Català"
        case .hr: return "Hrvatski"
        case .cs: return "Čeština"
        case .da: return "Dansk"
        case .nl: return "Nederlands"
        case .fi: return "Suomi"
        case .el: return "Ελληνικά"
        case .gu: return "ગુજરાતી"
        case .he: return "עברית"
        case .hi: return "हिन्दी"
        case .hu: return "Magyar"
        case .kn: return "ಕನ್ನಡ"
        case .ko: return "한국어"
        case .ms: return "Bahasa Melayu"
        case .ml: return "മലയാളം"
        case .mr: return "मराठी"
        case .or: return "ଓଡ଼ିଆ"
        case .pa: return "ਪੰਜਾਬੀ"
        case .ro: return "Română"
        case .ru: return "Русский"
        case .sk: return "Slovenčina"
        case .sl: return "Slovenščina"
        case .ta: return "தமிழ்"
        case .te: return "తెలుగు"
        case .th: return "ไทย"
        case .tr: return "Türkçe"
        case .ur: return "اردو"
        case .vi: return "Tiếng Việt"
        case .indonesian: return "Bahasa Indonesia"
        case .zhHans: return "简体中文"
        case .zhHant: return "繁體中文"
        case .enAU: return "English (Australia)"
        case .enCA: return "English (Canada)"
        case .enGB: return "English (UK)"
        case .frCA: return "Français (Canada)"
        }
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

    private let languageKey = "selectedAppLanguage"

    /// `nil` means "follow the system language".
    var language: AppLanguage? {
        didSet {
            if let language {
                UserDefaults.standard.set(language.rawValue, forKey: languageKey)
            } else {
                UserDefaults.standard.removeObject(forKey: languageKey)
            }
        }
    }

    /// The `.lproj` bundle matching the selected language. `String(localized:)`
    /// and `Text(_:)` resolve their locale once per process and ignore later
    /// changes, so switching languages live requires passing this bundle
    /// explicitly to every lookup (see `L(_:)` below) instead of relying on
    /// the system's default bundle.
    var bundle: Bundle {
        guard let code = language?.code,
              let path = Bundle.main.path(forResource: code, ofType: "lproj") else {
            return .main
        }
        return Bundle(path: path) ?? .main
    }

    /// Locale matching the selected language, used so plural-category
    /// selection (e.g. Polish "few" vs. "many") follows the in-app language
    /// override instead of the system's locale when they differ.
    var interfaceLocale: Locale {
        guard let language else { return .current }
        return Locale(identifier: language.code)
    }

    /// Code of the language the UI is effectively shown in: the user's
    /// override if set, otherwise the bundle localization picked by the system.
    var effectiveLanguageCode: String {
        language?.code ?? Bundle.main.preferredLocalizations.first ?? "en"
    }

    /// Mirrors the interface for right-to-left languages (Arabic, Hebrew,
    /// Urdu) and keeps it left-to-right otherwise, even when the watch's
    /// system language is RTL but the user picked an LTR language in-app.
    var layoutDirection: LayoutDirection {
        Locale.Language(identifier: effectiveLanguageCode).characterDirection == .rightToLeft ? .rightToLeft : .leftToRight
    }

    /// Human-readable name of the language currently used by the app UI. Uses
    /// the user's override if set, otherwise the effective bundle localization.
    var displayName: String {
        let code = language?.code ?? Bundle.main.preferredLocalizations.first ?? "en"
        if let match = AppLanguage(rawValue: code) { return match.displayName }
        let base = String(code.prefix(2))
        if let match = AppLanguage.allCases.first(where: { $0.code.hasPrefix(base) }) { return match.displayName }
        return "English"
    }

    init() {
        let stored = UserDefaults.standard.string(forKey: languageKey)
        self.language = stored.flatMap { AppLanguage(rawValue: $0) }
    }
}

/// Looks up a localized string using the app's selected interface language.
/// Replaces `String(localized:)` throughout the app so language switches take
/// effect immediately, instead of using the system's cached preferred locale.
@MainActor
func L(_ key: String.LocalizationValue) -> String {
    String(localized: key, bundle: LanguageManager.shared.bundle, locale: LanguageManager.shared.interfaceLocale)
}
