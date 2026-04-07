import Foundation

/// Represents a supported language for OCR/translation
struct SupportedLanguage: Identifiable, Hashable, Sendable {
    let code: String
    let name: String
    let nativeName: String

    var id: String { code }
}

/// Manages available languages for OCR recognition and translation
@MainActor
final class LanguageManager {
    static let shared = LanguageManager()

    /// All supported languages for OCR/translation
    let supportedLanguages: [SupportedLanguage] = [
        SupportedLanguage(code: "en", name: "English", nativeName: "English"),
        SupportedLanguage(code: "es", name: "Spanish", nativeName: "Espanol"),
        SupportedLanguage(code: "fr", name: "French", nativeName: "Francais"),
        SupportedLanguage(code: "de", name: "German", nativeName: "Deutsch"),
        SupportedLanguage(code: "it", name: "Italian", nativeName: "Italiano"),
        SupportedLanguage(code: "pt", name: "Portuguese", nativeName: "Portugues"),
        SupportedLanguage(code: "zh-Hans", name: "Chinese (Simplified)", nativeName: "中文（简体）"),
        SupportedLanguage(code: "zh-Hant", name: "Chinese (Traditional)", nativeName: "中文（繁體）"),
        SupportedLanguage(code: "ja", name: "Japanese", nativeName: "Nihongo"),
        SupportedLanguage(code: "ko", name: "Korean", nativeName: "Hangugeo"),
        SupportedLanguage(code: "ru", name: "Russian", nativeName: "Russkiy"),
        SupportedLanguage(code: "ar", name: "Arabic", nativeName: "al-Arabiyyah"),
        SupportedLanguage(code: "hi", name: "Hindi", nativeName: "Hindi"),
        SupportedLanguage(code: "th", name: "Thai", nativeName: "Phasa Thai"),
        SupportedLanguage(code: "vi", name: "Vietnamese", nativeName: "Tieng Viet"),
        SupportedLanguage(code: "nl", name: "Dutch", nativeName: "Nederlands"),
        SupportedLanguage(code: "pl", name: "Polish", nativeName: "Polski"),
        SupportedLanguage(code: "tr", name: "Turkish", nativeName: "Turkce"),
        SupportedLanguage(code: "uk", name: "Ukrainian", nativeName: "Ukrainska"),
        SupportedLanguage(code: "sv", name: "Swedish", nativeName: "Svenska"),
        SupportedLanguage(code: "da", name: "Danish", nativeName: "Dansk"),
    ]

    private init() {}

    /// Get language by code
    func language(for code: String) -> SupportedLanguage? {
        supportedLanguages.first { $0.code == code }
    }

    /// Get display names for selected language codes
    func displayNames(for codes: [String]) -> [String] {
        codes.compactMap { code in
            language(for: code)?.name
        }
    }
}
