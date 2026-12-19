import Foundation
import Observation

nonisolated enum SupportedLocale: String, CaseIterable, Sendable {
    case zhTW = "zh-TW"
    case en

    static let fallback: SupportedLocale = .zhTW

    var acceptLanguage: String { rawValue }

    var locale: Locale { Locale(identifier: rawValue) }

    var lprojName: String {
        switch self {
        case .zhTW: "zh-Hant"
        case .en: "en"
        }
    }

    /// The first supported language in the device's preferred list (any `zh*` maps to zh-TW).
    static func resolve(preferredLanguages: [String]) -> SupportedLocale {
        for tag in preferredLanguages {
            let lower = tag.lowercased()
            if lower.hasPrefix("zh") { return .zhTW }
            if lower.hasPrefix("en") { return .en }
        }
        return fallback
    }

    static func resolve(_ preference: LanguagePreference, preferredLanguages: [String] = Locale.preferredLanguages) -> SupportedLocale {
        switch preference {
        case .system: resolve(preferredLanguages: preferredLanguages)
        case .en: .en
        case .zhTW: .zhTW
        }
    }
}

/// Looks up strings in the language chosen in Settings, which can differ from the device language.
/// Views that call `L(_:)` while rendering re-render when the language changes.
@Observable
final class Localizer {
    static let shared = Localizer()

    private(set) var language: SupportedLocale = .fallback
    @ObservationIgnored private var bundle: Bundle = .main
    @ObservationIgnored private let fallbackBundle: Bundle

    private init() {
        fallbackBundle = Self.bundle(for: .fallback)
        apply(.fallback)
    }

    func apply(_ language: SupportedLocale) {
        bundle = Self.bundle(for: language)
        if self.language != language {
            self.language = language
        }
    }

    func string(_ key: String) -> String {
        _ = language
        let missing = "\u{0}"
        let value = bundle.localizedString(forKey: key, value: missing, table: nil)
        return value == missing ? fallbackBundle.localizedString(forKey: key, value: key, table: nil) : value
    }

    private static func bundle(for language: SupportedLocale) -> Bundle {
        Bundle.main.path(forResource: language.lprojName, ofType: "lproj").flatMap(Bundle.init(path:)) ?? .main
    }
}

/// Localized string for `key` (`<namespace>.<path>` from the former i18n JSON), formatted with `arguments`.
func L(_ key: String, _ arguments: String...) -> String {
    let format = Localizer.shared.string(key)
    guard !arguments.isEmpty else {
        return format
    }
    return String(format: format, locale: Localizer.shared.language.locale, arguments: arguments.map { $0 as CVarArg })
}

/// Plural-aware string for `<key>_one` / `<key>_other`.
func LPlural(_ key: String, count: Int) -> String {
    L(count == 1 ? "\(key)_one" : "\(key)_other", String(count))
}

enum Formatters {
    /// Like `Intl.DateTimeFormat(locale, { year, month: 'short', day, hour, minute: '2-digit' })`.
    static func dateTime(milliseconds: Int64) -> String {
        let date = Date(timeIntervalSince1970: TimeInterval(milliseconds) / 1000)
        return date.formatted(
            Date.FormatStyle(locale: Localizer.shared.language.locale)
                .year().month(.abbreviated).day().hour().minute(.twoDigits)
        )
    }

    /// Like `Number.prototype.toLocaleString('en-US')`.
    static func number(_ value: Double) -> String {
        value.formatted(.number.locale(Locale(identifier: "en_US")).precision(.fractionLength(0...3)))
    }

    /// Like JavaScript string interpolation of a number (`79`, `7.9`).
    static func plainNumber(_ value: Double) -> String {
        value.rounded() == value && abs(value) < 1e15 ? String(Int64(value)) : String(value)
    }
}
