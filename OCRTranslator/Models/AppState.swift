import Foundation
import CoreGraphics

/// Represents the current status of the app
enum AppStatus: Equatable, Sendable {
    case ready
    case capturing
    case unconfigured
    case error(String)
}

/// Screens available in the main popover
enum PopoverScreen: Sendable {
    case empty
    case result
    case settings
    case permissionError
}

/// Main application state using Swift 5.9+ @Observable macro
@MainActor
@Observable
final class AppState {
    var status: AppStatus = .unconfigured
    var isPopoverShown: Bool = false
    var currentScreen: PopoverScreen = .empty
    var lastCapturedImage: CGImage?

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
