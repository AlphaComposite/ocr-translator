import Foundation

/// Represents which OCR backend was used
enum OCRBackend: String, Sendable, Codable {
    case appleVision = "Apple Vision"
    case googleVision = "Google Cloud Vision"
}

/// Errors that can occur during OCR processing
enum OCRError: Error, LocalizedError {
    case missingAPIKey
    case googleVisionKeyRequired
    case recognitionFailed(String)
    case imageEncodingFailed
    case networkError(String)

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "API key is missing"
        case .googleVisionKeyRequired:
            return "Google Vision API key is required for the selected languages"
        case .recognitionFailed(let message):
            return "OCR recognition failed: \(message)"
        case .imageEncodingFailed:
            return "Failed to encode image for processing"
        case .networkError(let message):
            return "Network error: \(message)"
        }
    }
}

/// Result of an OCR operation
struct OCRResult: Sendable {
    let text: String
    let confidence: Float
    let backendUsed: OCRBackend
    let detectedLanguage: String?

    var isEmpty: Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
