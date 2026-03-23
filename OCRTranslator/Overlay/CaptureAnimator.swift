import AppKit

/// Handles visual feedback animations for screen capture
@MainActor
final class CaptureAnimator {
    static let shared = CaptureAnimator()

    private var flashWindows: [NSWindow] = []
    private var flyWindow: NSWindow?

    private init() {}

    /// Shows a brief white flash across all screens then fades out
    func flashCapture() {
        // Clean up any existing flash windows
        flashWindows.forEach { $0.orderOut(nil) }
        flashWindows.removeAll()

        // Create a flash window for each screen
        for screen in NSScreen.screens {
            let window = NSWindow(
                contentRect: screen.frame,
                styleMask: .borderless,
                backing: .buffered,
                defer: false
            )
            window.level = .screenSaver
            window.backgroundColor = .white
            window.isOpaque = false
            window.alphaValue = 0
            window.ignoresMouseEvents = true
            window.collectionBehavior = [.canJoinAllSpaces, .stationary]

            flashWindows.append(window)
            window.orderFrontRegardless()
        }

        // Fade in quickly
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.05
            for window in flashWindows {
                window.animator().alphaValue = 1.0
            }
        }, completionHandler: { [weak self] in
            Task { @MainActor in
                guard let self else { return }

                // Fade out more slowly
                NSAnimationContext.runAnimationGroup({ context in
                    context.duration = 0.15
                    MainActor.assumeIsolated {
                        for window in self.flashWindows {
                            window.animator().alphaValue = 0
                        }
                    }
                }, completionHandler: { [weak self] in
                    Task { @MainActor in
                        guard let self else { return }

                        // Clean up
                        self.flashWindows.forEach { $0.orderOut(nil) }
                        self.flashWindows.removeAll()
                    }
                })
            }
        })
    }

    /// Animates a thumbnail of the captured image flying from captureRect to the menubar icon position
    func flyThumbnail(image: CGImage, from captureRect: CGRect, to targetPoint: CGPoint) {
        // Clean up any existing fly window
        flyWindow?.orderOut(nil)

        // Create the thumbnail image
        let nsImage = NSImage(cgImage: image, size: NSSize(width: image.width, height: image.height))

        // Calculate the starting frame (match the capture rect)
        let startFrame = NSRect(
            x: captureRect.origin.x,
            y: captureRect.origin.y,
            width: captureRect.width,
            height: captureRect.height
        )

        // Create window
        let window = NSWindow(
            contentRect: startFrame,
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        window.level = .screenSaver
        window.backgroundColor = .clear
        window.isOpaque = false
        window.hasShadow = true
        window.ignoresMouseEvents = true
        window.collectionBehavior = [.canJoinAllSpaces, .stationary]

        // Create image view
        let imageView = NSImageView(frame: NSRect(origin: .zero, size: startFrame.size))
        imageView.image = nsImage
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.wantsLayer = true
        imageView.layer?.cornerRadius = 4
        imageView.layer?.masksToBounds = true

        window.contentView = imageView
        window.orderFrontRegardless()
        flyWindow = window

        // Calculate end frame (32x32 at target point)
        let endSize: CGFloat = 32
        let endFrame = NSRect(
            x: targetPoint.x - endSize / 2,
            y: targetPoint.y - endSize / 2,
            width: endSize,
            height: endSize
        )

        // Animate to target
        NSAnimationContext.runAnimationGroup({ [weak self] context in
            context.duration = 0.4
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            window.animator().setFrame(endFrame, display: true)
            window.animator().alphaValue = 0.3
            self?.flyWindow = window
        }, completionHandler: { [weak self] in
            Task { @MainActor in
                window.orderOut(nil)
                self?.flyWindow = nil
            }
        })
    }
}
