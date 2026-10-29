import Foundation
import CoreGraphics

/// Represents the current status of the app
enum AppStatus: Equatable, Sendable {
    case ready
    case capturing
    case processingOCR
    case translating
    case unconfigured
    case error(String)
}

/// Details for an error displayed in the popover
struct ErrorDetails: Sendable {
    let title: String
    let message: String
    let buttonTitle: String
    let opensScreenRecordingSettings: Bool

    static let screenRecordingPermission = ErrorDetails(
        title: "Screen Recording Permission Required",
        message: "OCR Translator needs Screen Recording permission to capture screen regions for text recognition.",
        buttonTitle: "Open System Settings",
        opensScreenRecordingSettings: true
    )

    static let missingOpenAIKey = ErrorDetails(
        title: "Translation Provider Required",
        message: "Configure your provider, model, and API key in Settings to enable translation.",
        buttonTitle: "Open Settings",
        opensScreenRecordingSettings: false
    )

    static func generic(_ message: String) -> ErrorDetails {
        ErrorDetails(
            title: "Something Went Wrong",
            message: message,
            buttonTitle: "Dismiss",
            opensScreenRecordingSettings: false
        )
    }
}

/// Screens available in the main popover
enum PopoverScreen: Sendable {
    case empty
    case result
    case settings
    case error(ErrorDetails)

    var popoverHeight: CGFloat {
        switch self {
        case .settings:
            return 380
        case .empty, .result, .error:
            return 480
        }
    }
}

/// Main application state using Swift 5.9+ @Observable macro
@MainActor
@Observable
final class AppState {
    var status: AppStatus = .unconfigured
    var isPopoverShown: Bool = false
    var currentScreen: PopoverScreen = .empty
    var lastCapturedImage: CGImage?
    var lastOCRResult: OCRResult?
    var lastTranslationResult: TranslationResult?
    /// Source language for OCR. "auto" uses Vision's automaticallyDetectsLanguage; otherwise a BCP-47 code.
    var sourceLanguage: String = AppSettings.shared.sourceLanguage {
        didSet { AppSettings.shared.sourceLanguage = sourceLanguage }
    }

    /// Whether the app has been configured
    var isConfigured: Bool {
        status != .unconfigured
    }

    /// Color for the menubar status dot
    var statusColor: StatusColor {
        switch status {
        case .ready:
            return .green
        case .capturing:
            return .green
        case .processingOCR:
            return .green
        case .translating:
            return .green
        case .unconfigured:
            return .gray
        case .error:
            return .red
        }
    }

    enum StatusColor {
        case green
        case gray
        case red
    }
}
