import Foundation
import CoreGraphics

/// Routes OCR requests to the appropriate backend based on language support and API key availability
@MainActor
final class OCRRouter {

    static let shared = OCRRouter()

    private let appleVisionService = AppleVisionOCRService()
    private let googleVisionService = GoogleVisionOCRService()
    private var appleVisionSupportedLanguages: Set<String> = []

    private init() {
        loadAppleVisionLanguages()
    }

    private func loadAppleVisionLanguages() {
        do {
            appleVisionSupportedLanguages = try AppleVisionOCRService.supportedLanguages()
        } catch {
            // Default to common languages if we can't load the list
            appleVisionSupportedLanguages = ["en", "fr", "de", "es", "it", "pt", "zh-Hans", "zh-Hant", "ja", "ko"]
        }
    }

    /// Recognizes text in an image, routing to the appropriate OCR backend
    func recognizeText(in image: CGImage, languages: [String]) async throws -> OCRResult {
        // Empty languages = auto-detect mode: always use Apple Vision (local, free, private)
        if languages.isEmpty {
            return try await appleVisionService.recognizeText(in: image, languages: [])
        }

        // Check if all requested languages are supported by Apple Vision
        let allLanguagesSupported = languages.allSatisfy { language in
            appleVisionSupportedLanguages.contains(language) ||
            appleVisionSupportedLanguages.contains(where: { $0.hasPrefix(language) || language.hasPrefix($0) })
        }

        if allLanguagesSupported {
            // Use Apple Vision for supported languages
            return try await appleVisionService.recognizeText(in: image, languages: languages)
        }

        // Check if Google Vision API key is available
        guard SecureKeyStore.exists(service: SecureKeyStore.googleVisionKeyService) else {
            throw OCRError.googleVisionKeyRequired
        }

        // Use Google Vision for unsupported languages
        return try await googleVisionService.recognizeText(in: image, languages: languages)
    }

    /// Returns the set of languages supported by Apple Vision
    var supportedAppleVisionLanguages: Set<String> {
        appleVisionSupportedLanguages
    }
}
