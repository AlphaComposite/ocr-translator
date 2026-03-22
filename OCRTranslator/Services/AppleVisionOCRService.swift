import Foundation
import Vision
import CoreGraphics

/// OCR service using Apple's Vision framework
final class AppleVisionOCRService: OCRService, Sendable {

    private nonisolated(unsafe) static var _cachedSupportedLanguages: Set<String>? = nil

    /// Returns the set of languages supported by Apple Vision OCR
    static func supportedLanguages() throws -> Set<String> {
        if let cached = _cachedSupportedLanguages { return cached }
        let languages = try VNRecognizeTextRequest.supportedRecognitionLanguages(
            for: .accurate,
            revision: VNRecognizeTextRequestRevision3
        )
        let result = Set(languages)
        _cachedSupportedLanguages = result
        return result
    }

    func recognizeText(in image: CGImage, languages: [String]) async throws -> OCRResult {
        try await withCheckedThrowingContinuation { continuation in
            let request = VNRecognizeTextRequest { request, error in
                if let error = error {
                    continuation.resume(throwing: OCRError.recognitionFailed(error.localizedDescription))
                    return
                }

                guard let observations = request.results as? [VNRecognizedTextObservation] else {
                    continuation.resume(throwing: OCRError.recognitionFailed("No text observations returned"))
                    return
                }

                var recognizedTexts: [String] = []
                var totalConfidence: Float = 0
                var observationCount = 0

                for observation in observations {
                    if let topCandidate = observation.topCandidates(1).first {
                        recognizedTexts.append(topCandidate.string)
                        totalConfidence += topCandidate.confidence
                        observationCount += 1
                    }
                }

                let text = recognizedTexts.joined(separator: "\n")
                let averageConfidence = observationCount > 0 ? totalConfidence / Float(observationCount) : 0

                let result = OCRResult(
                    text: text,
                    confidence: averageConfidence,
                    backendUsed: .appleVision,
                    detectedLanguage: languages.first
                )

                continuation.resume(returning: result)
            }

            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true

            if !languages.isEmpty {
                request.recognitionLanguages = languages
            }

            let handler = VNImageRequestHandler(cgImage: image, options: [:])

            do {
                try handler.perform([request])
            } catch {
                continuation.resume(throwing: OCRError.recognitionFailed(error.localizedDescription))
            }
        }
    }
}
