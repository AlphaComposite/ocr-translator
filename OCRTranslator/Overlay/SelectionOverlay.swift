import AppKit

/// Public facade for the selection overlay system
@MainActor
final class SelectionOverlay {
    private let controller = SelectionOverlayController()

    /// Show the selection overlay on the active screen
    /// - Parameters:
    ///   - onCapture: Called with the captured CGImage when selection is confirmed
    ///   - onCancel: Called when selection is cancelled (ESC pressed)
    func show(onCapture: @escaping (CGImage) -> Void, onCancel: @escaping () -> Void) {
        controller.show(onCapture: onCapture, onCancel: onCancel)
    }

    /// Dismiss the overlay if visible
    func dismiss() {
        controller.dismiss()
    }
}
