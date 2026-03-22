import Foundation

/// Errors that can occur during translation
enum TranslationError: Error, LocalizedError, Equatable {
    case missingAPIKey
    case translationFailed
    case networkError(String)
    case apiError(String)

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "API key not configured"
        case .translationFailed:
            return "Invalid response from translation service"
        case .networkError(let message):
            return "Network error: \(message)"
        case .apiError(let message):
            return "API error: \(message)"
        }
    }
}

/// Protocol for translation services
protocol TranslationService: Sendable {
    func translate(_ text: String, from sourceLang: String?, to targetLang: String) async throws -> TranslationResult
}
