import Foundation
import CoreGraphics

/// Protocol for OCR services
protocol OCRService: Sendable {
    func recognizeText(in image: CGImage, languages: [String]) async throws -> OCRResult
}
