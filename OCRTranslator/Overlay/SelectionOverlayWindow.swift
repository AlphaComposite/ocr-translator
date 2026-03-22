import AppKit

final class SelectionOverlayWindow: NSWindow {

    convenience init(screen: NSScreen) {
        self.init(
            contentRect: screen.frame,
            styleMask: [],
            backing: .buffered,
            defer: false
        )

        setFrame(screen.frame, display: false)
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        ignoresMouseEvents = false
        acceptsMouseMovedEvents = true
        level = .screenSaver
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}
