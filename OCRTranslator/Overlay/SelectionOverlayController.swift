import AppKit

@MainActor
final class SelectionOverlayController: SelectionOverlayViewDelegate {
    private var window: SelectionOverlayWindow?
    private var overlayView: SelectionOverlayView?

    private var onCapture: ((CGImage, CGRect) -> Void)?
    private var onCancel: (() -> Void)?

    func show(onCapture: @escaping (CGImage, CGRect) -> Void, onCancel: @escaping () -> Void) {
        guard let screen = CaptureService.activeScreen() else { return }

        self.onCapture = onCapture
        self.onCancel = onCancel

        // Create window
        let window = SelectionOverlayWindow(screen: screen)
        self.window = window

        // Create and configure overlay view
        let overlayView = SelectionOverlayView(frame: screen.frame)
        overlayView.delegate = self
        self.overlayView = overlayView

        window.contentView = overlayView
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(overlayView)

        // Activate app to receive key events
        NSApp.activate(ignoringOtherApps: true)
    }

    func dismiss() {
        window?.orderOut(nil)
        window = nil
        overlayView = nil
        onCapture = nil
        onCancel = nil
    }

    // MARK: - SelectionOverlayViewDelegate

    nonisolated func selectionOverlayDidCancel() {
        Task { @MainActor in
            let cancelHandler = onCancel
            dismiss()
            cancelHandler?()
        }
    }

    nonisolated func selectionOverlayDidSelect(rect: NSRect) {
        Task { @MainActor in
            guard let windowNumber = window?.windowNumber else {
                dismiss()
                onCancel?()
                return
            }

            // Capture before dismissing
            let capturedImage = CaptureService.capture(
                rect: rect,
                excludingWindow: CGWindowID(windowNumber)
            )

            let captureHandler = onCapture
            dismiss()

            if let image = capturedImage {
                captureHandler?(image, rect)
            }
        }
    }
}
