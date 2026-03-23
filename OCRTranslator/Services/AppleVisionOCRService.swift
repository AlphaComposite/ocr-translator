import Foundation
import Vision
import CoreGraphics

/// OCR service using Apple's Vision framework
final class AppleVisionOCRService: OCRService, Sendable {

    private nonisolated(unsafe) static var _cachedSupportedLanguages: Set<String>? = nil

    private struct TextObservation {
        let text: String
        let confidence: Float
        let boundingBox: CGRect
    }

    private struct ReconstructedLine {
        let text: String
        let boundingBox: CGRect
    }

    /// Returns the set of languages supported by Apple Vision OCR
    static func supportedLanguages() throws -> Set<String> {
        if let cached = _cachedSupportedLanguages { return cached }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        let languages = try request.supportedRecognitionLanguages()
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

                // Collect observations with their text and bounding boxes.
                var textObservations: [TextObservation] = []
                var totalConfidence: Float = 0

                for observation in observations {
                    if let topCandidate = observation.topCandidates(1).first {
                        textObservations.append(TextObservation(
                            text: topCandidate.string,
                            confidence: topCandidate.confidence,
                            boundingBox: observation.boundingBox
                        ))
                        totalConfidence += topCandidate.confidence
                    }
                }

                let reconstructedLines = self.reconstructLines(from: textObservations)
                let text = self.reflowParagraphs(from: reconstructedLines)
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

    private func reconstructLines(from observations: [TextObservation]) -> [ReconstructedLine] {
        let sortedObservations = observations.sorted { $0.boundingBox.minY > $1.boundingBox.minY }
        var groupedLines: [[TextObservation]] = []

        for observation in sortedObservations {
            var matchingLineIndex: Int?
            var bestDistance: CGFloat = .greatestFiniteMagnitude

            for index in groupedLines.indices {
                let lineMidY = groupedLines[index].reduce(CGFloat.zero) { $0 + $1.boundingBox.midY } / CGFloat(groupedLines[index].count)
                let lineHeight = groupedLines[index].reduce(CGFloat.zero) { $0 + $1.boundingBox.height } / CGFloat(groupedLines[index].count)
                let lineThreshold = max(lineHeight, observation.boundingBox.height) * 0.35
                let distance = abs(observation.boundingBox.midY - lineMidY)

                if distance < lineThreshold && distance < bestDistance {
                    matchingLineIndex = index
                    bestDistance = distance
                }
            }

            if let matchingLineIndex {
                groupedLines[matchingLineIndex].append(observation)
            } else {
                groupedLines.append([observation])
            }
        }

        return groupedLines
            .map { line in
                let sortedWords = line.sorted { $0.boundingBox.minX < $1.boundingBox.minX }
                let lineText = sortedWords.map(\.text).joined(separator: " ")
                let lineBounds = sortedWords.dropFirst().reduce(sortedWords[0].boundingBox) { partial, word in
                    partial.union(word.boundingBox)
                }

                return ReconstructedLine(text: lineText, boundingBox: lineBounds)
            }
            .sorted { $0.boundingBox.midY > $1.boundingBox.midY }
    }

    private func reflowParagraphs(from lines: [ReconstructedLine]) -> String {
        guard !lines.isEmpty else { return "" }

        let averageLineHeight = lines.reduce(CGFloat.zero) { $0 + $1.boundingBox.height } / CGFloat(lines.count)
        let averageLineWidth = lines.reduce(CGFloat.zero) { $0 + $1.boundingBox.width } / CGFloat(lines.count)

        func shouldJoinLines(_ previous: ReconstructedLine, _ current: ReconstructedLine) -> Bool {
            let verticalGap = previous.boundingBox.minY - current.boundingBox.maxY
            let leftAlignmentDelta = abs(previous.boundingBox.minX - current.boundingBox.minX)
            let rightAlignmentDelta = abs(previous.boundingBox.maxX - current.boundingBox.maxX)
            let overlapWidth = min(previous.boundingBox.maxX, current.boundingBox.maxX) - max(previous.boundingBox.minX, current.boundingBox.minX)
            let minLineWidth = min(previous.boundingBox.width, current.boundingBox.width)
            let overlapRatio = minLineWidth > 0 ? max(0, overlapWidth) / minLineWidth : 0
            let isBodyTextCandidate = min(previous.boundingBox.width, current.boundingBox.width) > averageLineWidth * 0.75
            let endsParagraph = previous.text.last.map { ".!?…:".contains($0) } ?? false
            let startsIndented = current.boundingBox.minX - previous.boundingBox.minX > 0.05

            return verticalGap < averageLineHeight * 1.2
                && !endsParagraph
                && !startsIndented
                && isBodyTextCandidate
                && (leftAlignmentDelta < 0.025 || rightAlignmentDelta < 0.04 || overlapRatio > 0.8)
        }

        var paragraphs: [String] = []
        var currentParagraph = lines[0]

        for line in lines.dropFirst() {
            if shouldJoinLines(currentParagraph, line) {
                let mergedText: String
                if currentParagraph.text.hasSuffix("-") {
                    mergedText = String(currentParagraph.text.dropLast()) + line.text
                } else {
                    mergedText = currentParagraph.text + " " + line.text
                }

                currentParagraph = ReconstructedLine(
                    text: mergedText,
                    boundingBox: currentParagraph.boundingBox.union(line.boundingBox)
                )
            } else {
                paragraphs.append(currentParagraph.text)
                currentParagraph = line
            }
        }

        paragraphs.append(currentParagraph.text)
        return paragraphs.joined(separator: "\n")
    }
}
