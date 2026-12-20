import Foundation
import Observation

/// The app language. Parents can pick one in the parents' area; otherwise the device language list decides.
@Observable
final class AppLanguage {
    static let shared = AppLanguage()

    /// Languages the app ships with, in the order shown in the picker.
    static let available = ["de", "en"]

    private static let storageKey = "appLanguage"

    /// Chosen language code, or nil to follow the device.
    var override: String? {
        didSet { UserDefaults.standard.set(override, forKey: Self.storageKey) }
    }

    private init() {
        let stored = UserDefaults.standard.string(forKey: Self.storageKey)
        // Straight into storage: reading the setting must not write it back.
        _override = stored.flatMap { Self.available.contains($0) ? $0 : nil }
    }

    /// The language actually in use.
    var current: String { override ?? Bundle.main.preferredLocalizations.first ?? ContentLanguage.fallback }

    var locale: Locale { Locale(identifier: current) }

    /// Name of a language in that language, e.g. "Deutsch".
    static func displayName(_ code: String) -> String {
        Locale(identifier: code).localizedString(forLanguageCode: code)?.capitalized(with: Locale(identifier: code)) ?? code
    }
}

/// Language used when a content text has no entry for the current app language.
enum ContentLanguage {
    static let fallback = "de"

    /// App languages in order of preference: the parents' choice, then the device list, then German.
    static var preferred: [String] {
        let device = Bundle.main.preferredLocalizations
        if let chosen = AppLanguage.shared.override { return [chosen] + device + [fallback] }
        return device + [fallback]
    }
}

extension Dictionary where Key == String {
    /// Picks the value for the best matching app language, falling back to German, then to any entry.
    var localized: Value? {
        for language in ContentLanguage.preferred {
            if let value = self[language] { return value }
        }
        return values.first
    }
}

/// A text in several languages, stored in JSON as `{"de": "…", "en": "…"}`.
struct LocalizedText: Decodable, Hashable {
    let values: [String: String]

    init(_ values: [String: String]) {
        self.values = values
    }

    init(from decoder: Decoder) throws {
        values = try decoder.singleValueContainer().decode([String: String].self)
    }

    var text: String { values.localized ?? "" }
}

/// A list of texts in several languages, stored as `{"de": ["…", "…"]}`.
struct LocalizedList: Decodable, Hashable {
    let values: [String: [String]]

    init(from decoder: Decoder) throws {
        values = try decoder.singleValueContainer().decode([String: [String]].self)
    }

    var items: [String] { values.localized ?? [] }
}
