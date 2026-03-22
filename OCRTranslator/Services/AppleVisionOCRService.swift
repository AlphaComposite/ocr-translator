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

                // Collect observations with their text and bounding boxes
                var textObservations: [(text: String, confidence: Float, boundingBox: CGRect)] = []
                var totalConfidence: Float = 0

                for observation in observations {
                    if let topCandidate = observation.topCandidates(1).first {
                        textObservations.append((
                            text: topCandidate.string,
                            confidence: topCandidate.confidence,
                            boundingBox: observation.boundingBox
                        ))
                        totalConfidence += topCandidate.confidence
                    }
                }

                // Sort by Y position descending (Vision coords: 0=bottom, 1=top, so higher minY = higher on screen)
                textObservations.sort { $0.boundingBox.minY > $1.boundingBox.minY }

                // Calculate average bounding box height for line grouping threshold
                let avgHeight = textObservations.isEmpty ? 0 :
                    textObservations.reduce(0.0) { $0 + $1.boundingBox.height } / CGFloat(textObservations.count)
                let lineThreshold = avgHeight * 0.6

                // Group observations into lines based on Y proximity
                var lines: [[(text: String, confidence: Float, boundingBox: CGRect)]] = []
                for obs in textObservations {
                    var addedToLine = false
                    for i in lines.indices {
                        if let first = lines[i].first,
                           abs(obs.boundingBox.midY - first.boundingBox.midY) < lineThreshold {
                            lines[i].append(obs)
                            addedToLine = true
                            break
                        }
                    }
                    if !addedToLine {
                        lines.append([obs])
                    }
                }

                // Sort each line by X position (left to right) and join with spaces
                let lineStrings = lines.map { line in
                    line.sorted { $0.boundingBox.minX < $1.boundingBox.minX }
                        .map { $0.text }
                        .joined(separator: " ")
                }

                let text = lineStrings.joined(separator: "\n")
                let averageConfidence = textObservations.isEmpty ? 0 : totalConfidence / Float(textObservations.count)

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
