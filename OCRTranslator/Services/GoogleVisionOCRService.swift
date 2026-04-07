import Foundation
import CoreGraphics
import AppKit

/// OCR service using Google Cloud Vision API
final class GoogleVisionOCRService: OCRService, Sendable {

    private let apiEndpoint = "https://vision.googleapis.com/v1/images:annotate"

    func recognizeText(in image: CGImage, languages: [String]) async throws -> OCRResult {
        // Retrieve API key from keychain
        let apiKey: String
        do {
            apiKey = try SecureKeyStore.retrieve(service: SecureKeyStore.googleVisionKeyService)
        } catch {
            throw OCRError.missingAPIKey
        }

        // Encode image as base64 PNG
        let base64Image = try encodeImageAsBase64(image)

        // Build request
        let url = URL(string: "\(apiEndpoint)?key=\(apiKey)")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let requestBody = GoogleVisionRequest(
            requests: [
                ImageRequest(
                    image: ImageContent(content: base64Image),
                    features: [Feature(type: "DOCUMENT_TEXT_DETECTION")]
                )
            ]
        )

        request.httpBody = try JSONEncoder().encode(requestBody)

        // Make request
        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw OCRError.networkError("Invalid response")
        }

        guard httpResponse.statusCode == 200 else {
            let errorMessage = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw OCRError.networkError("HTTP \(httpResponse.statusCode): \(errorMessage)")
        }

        // Parse response
        let visionResponse = try JSONDecoder().decode(GoogleVisionResponse.self, from: data)

        guard let firstResponse = visionResponse.responses.first else {
            throw OCRError.recognitionFailed("No response from Google Vision")
        }

        let text = firstResponse.fullTextAnnotation?.text ?? ""
        let detectedLanguage = firstResponse.fullTextAnnotation?.pages?.first?.property?.detectedLanguages?.first?.languageCode

        return OCRResult(
            text: text,
            confidence: 1.0, // Google doesn't provide overall confidence in this endpoint
            backendUsed: .googleVision,
            detectedLanguage: detectedLanguage
        )
    }

    private func encodeImageAsBase64(_ cgImage: CGImage) throws -> String {
        let nsImage = NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))

        guard let tiffData = nsImage.tiffRepresentation,
              let bitmapRep = NSBitmapImageRep(data: tiffData),
              let pngData = bitmapRep.representation(using: .png, properties: [:]) else {
            throw OCRError.imageEncodingFailed
        }

        return pngData.base64EncodedString()
    }
}

// MARK: - Request/Response Models

private struct GoogleVisionRequest: Encodable {
    let requests: [ImageRequest]
}

private struct ImageRequest: Encodable {
    let image: ImageContent
    let features: [Feature]
}

private struct ImageContent: Encodable {
    let content: String
}

private struct Feature: Encodable {
    let type: String
}

private struct GoogleVisionResponse: Decodable {
    let responses: [AnnotateImageResponse]
}

private struct AnnotateImageResponse: Decodable {
    let fullTextAnnotation: FullTextAnnotation?
}

private struct FullTextAnnotation: Decodable {
    let text: String?
    let pages: [Page]?
}

private struct Page: Decodable {
    let property: TextProperty?
}

private struct TextProperty: Decodable {
    let detectedLanguages: [DetectedLanguage]?
}

private struct DetectedLanguage: Decodable {
    let languageCode: String
}
