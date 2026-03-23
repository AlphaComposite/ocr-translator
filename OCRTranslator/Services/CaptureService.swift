import AppKit
import CoreGraphics
import ScreenCaptureKit

@MainActor
final class CaptureService {

    /// Check if Screen Recording permission is granted
    static func hasScreenCapturePermission() -> Bool {
        CGPreflightScreenCaptureAccess()
    }

    /// Request Screen Recording permission (opens system prompt if needed)
    static func requestScreenCapturePermission() -> Bool {
        CGRequestScreenCaptureAccess()
    }

    /// Capture a region of the screen in global screen coordinates.
    static func capture(rect: CGRect) async -> CGImage? {
        guard let screen = screenContaining(point: CGPoint(x: rect.midX, y: rect.midY)) else {
            return nil
        }

        // AppKit screen coordinates use a bottom-left origin. ScreenCaptureKit's
        // display-space screenshot APIs interpret the rect in display coordinates,
        // so we need to flip the selection within the active display.
        let captureRect = CGRect(
            x: rect.origin.x,
            y: screen.frame.minY + (screen.frame.maxY - rect.maxY),
            width: rect.width,
            height: rect.height
        )

        return try? await SCScreenshotManager.captureImage(in: captureRect)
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
