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

/// Screens available in the main popover
enum PopoverScreen: Sendable {
    case empty
    case result
    case settings
    case languageSettings
    case permissionError

    var popoverHeight: CGFloat {
        switch self {
        case .settings:
            return 380
        case .languageSettings:
            return 420
        case .empty, .result, .permissionError:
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
    var selectedLanguages: [String] = ["en"]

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
