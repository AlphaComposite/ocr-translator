import Foundation

/// Result of a translation operation
struct TranslationResult: Sendable {
    let translatedText: String
    let provider: String
    let sourceLanguage: String?
    let targetLanguage: String
}
