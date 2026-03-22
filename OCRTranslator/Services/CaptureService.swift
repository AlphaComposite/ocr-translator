import AppKit
import CoreGraphics

@MainActor
final class CaptureService {

    /// Check if Screen Recording permission is granted
    static func hasScreenCapturePermission() -> Bool {
        CGPreflightScreenCaptureAccess()
    }

    /// Request Screen Recording permission (opens system prompt if needed)
    static func requestScreenCapturePermission() {
        CGRequestScreenCaptureAccess()
    }

    /// Capture a region of the screen, excluding the specified window
    /// - Parameters:
    ///   - rect: The region to capture in screen coordinates
    ///   - excludingWindow: Window to exclude from capture (e.g., overlay window)
    /// - Returns: The captured image, or nil if capture fails
    static func capture(rect: CGRect, excludingWindow windowID: CGWindowID) -> CGImage? {
        // CGWindowListCreateImage uses top-left origin coordinate system
        // NSScreen uses bottom-left origin, so we need to convert
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(rect.origin) }) else {
            return nil
        }

        let screenHeight = screen.frame.height
        let flippedY = screenHeight - rect.origin.y - rect.height
        let captureRect = CGRect(x: rect.origin.x, y: flippedY, width: rect.width, height: rect.height)

        // Capture everything below the overlay window
        return CGWindowListCreateImage(
            captureRect,
            .optionOnScreenBelowWindow,
            windowID,
            [.boundsIgnoreFraming, .nominalResolution]
        )
    }

    /// Find the screen containing the given point
    static func screenContaining(point: NSPoint) -> NSScreen? {
        NSScreen.screens.first { $0.frame.contains(point) }
    }

    /// Get the active screen (screen containing the mouse cursor)
    static func activeScreen() -> NSScreen? {
        screenContaining(point: NSEvent.mouseLocation)
    }
}
