import AppKit

protocol SelectionOverlayViewDelegate: AnyObject {
    func selectionOverlayDidCancel()
    func selectionOverlayDidSelect(rect: NSRect)
}

final class SelectionOverlayView: NSView {
    weak var delegate: SelectionOverlayViewDelegate?

    private var mouseLocation: NSPoint = .zero
    private var isDragging = false
    private var dragStartPoint: NSPoint = .zero
    private var currentSelectionRect: NSRect = .zero
    private var showFlash = false

    private let dimColor = NSColor.black.withAlphaComponent(0.3)
    private let crosshairColor = NSColor.white.withAlphaComponent(0.7)
    private let selectionBorderColor = NSColor.white
    private let hudBackgroundColor = NSColor.black.withAlphaComponent(0.7)
    private let hudTextColor = NSColor.white
    private let crosshairWidth: CGFloat = 1.0
    private let minSelectionSize: CGFloat = 3.0

    override var acceptsFirstResponder: Bool { true }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setupTrackingArea()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupTrackingArea()
    }

    private func setupTrackingArea() {
        let trackingArea = NSTrackingArea(
            rect: bounds,
            options: [.activeAlways, .mouseMoved, .mouseEnteredAndExited, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(trackingArea)
    }

    // MARK: - Drawing

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        guard let context = NSGraphicsContext.current?.cgContext else { return }

        // Draw dim overlay
        drawDimOverlay(context: context)

        // Draw selection cutout if dragging
        if isDragging && currentSelectionRect.width > 0 && currentSelectionRect.height > 0 {
            drawSelectionCutout(context: context)
        }

        // Draw crosshairs
        drawCrosshairs(context: context)

        // Draw HUD
        drawHUD(context: context)

        // Draw flash effect
        if showFlash {
            drawFlash(context: context)
        }
    }

    private func drawDimOverlay(context: CGContext) {
        if isDragging && currentSelectionRect.width > 0 && currentSelectionRect.height > 0 {
            // Create path with selection cutout
            let path = NSBezierPath(rect: bounds)
            let selectionPath = NSBezierPath(rect: currentSelectionRect)
            path.append(selectionPath.reversed)
            dimColor.setFill()
            path.fill()
        } else {
            dimColor.setFill()
            NSBezierPath(rect: bounds).fill()
        }
    }

    private func drawSelectionCutout(context: CGContext) {
        // Draw selection border
        selectionBorderColor.setStroke()
        let borderPath = NSBezierPath(rect: currentSelectionRect)
        borderPath.lineWidth = 1.0
        borderPath.stroke()
    }

    private func drawCrosshairs(context: CGContext) {
        crosshairColor.setStroke()

        // Vertical line
        let verticalPath = NSBezierPath()
        verticalPath.move(to: NSPoint(x: mouseLocation.x, y: 0))
        verticalPath.line(to: NSPoint(x: mouseLocation.x, y: bounds.height))
        verticalPath.lineWidth = crosshairWidth
        verticalPath.stroke()

        // Horizontal line
        let horizontalPath = NSBezierPath()
        horizontalPath.move(to: NSPoint(x: 0, y: mouseLocation.y))
        horizontalPath.line(to: NSPoint(x: bounds.width, y: mouseLocation.y))
        horizontalPath.lineWidth = crosshairWidth
        horizontalPath.stroke()
    }

    private func drawHUD(context: CGContext) {
        let text: String
        if isDragging {
            let width = Int(abs(currentSelectionRect.width))
            let height = Int(abs(currentSelectionRect.height))
            text = "\(width) x \(height)"
        } else {
            let x = Int(mouseLocation.x + frame.origin.x)
            let y = Int(mouseLocation.y + frame.origin.y)
            text = "(\(x), \(y))"
        }

        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .medium),
            .foregroundColor: hudTextColor
        ]

        let textSize = (text as NSString).size(withAttributes: attributes)
        let padding: CGFloat = 8
        let hudWidth = textSize.width + padding * 2
        let hudHeight = textSize.height + padding

        // Position HUD near cursor but offset
        var hudX = mouseLocation.x + 20
        var hudY = mouseLocation.y + 20

        // Keep HUD within bounds
        if hudX + hudWidth > bounds.width {
            hudX = mouseLocation.x - hudWidth - 10
        }
        if hudY + hudHeight > bounds.height {
            hudY = mouseLocation.y - hudHeight - 10
        }

        let hudRect = NSRect(x: hudX, y: hudY, width: hudWidth, height: hudHeight)

        // Draw HUD background
        hudBackgroundColor.setFill()
        let hudPath = NSBezierPath(roundedRect: hudRect, xRadius: 4, yRadius: 4)
        hudPath.fill()

        // Draw text
        let textPoint = NSPoint(x: hudX + padding, y: hudY + (hudHeight - textSize.height) / 2)
        (text as NSString).draw(at: textPoint, withAttributes: attributes)
    }

    private func drawFlash(context: CGContext) {
        NSColor.white.withAlphaComponent(0.8).setStroke()
        let flashPath = NSBezierPath(rect: currentSelectionRect.insetBy(dx: -2, dy: -2))
        flashPath.lineWidth = 4.0
        flashPath.stroke()
    }

    // MARK: - Mouse Events

    override func mouseMoved(with event: NSEvent) {
        mouseLocation = convert(event.locationInWindow, from: nil)
        needsDisplay = true
    }

    override func mouseDown(with event: NSEvent) {
        dragStartPoint = convert(event.locationInWindow, from: nil)
        isDragging = true
        currentSelectionRect = .zero
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        mouseLocation = convert(event.locationInWindow, from: nil)
        updateSelectionRect()
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        mouseLocation = convert(event.locationInWindow, from: nil)
        updateSelectionRect()

        if currentSelectionRect.width >= minSelectionSize && currentSelectionRect.height >= minSelectionSize {
            // Valid selection - show flash then notify
            performFlashAnimation()
        } else {
            // Too small, cancel
            isDragging = false
            currentSelectionRect = .zero
            needsDisplay = true
        }
    }

    private func updateSelectionRect() {
        let minX = min(dragStartPoint.x, mouseLocation.x)
        let minY = min(dragStartPoint.y, mouseLocation.y)
        let width = abs(mouseLocation.x - dragStartPoint.x)
        let height = abs(mouseLocation.y - dragStartPoint.y)
        currentSelectionRect = NSRect(x: minX, y: minY, width: width, height: height)
    }

    private func performFlashAnimation() {
        showFlash = true
        needsDisplay = true

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            guard let self = self else { return }
            self.showFlash = false

            // Convert to screen coordinates
            let screenRect = self.convertToScreenCoordinates(self.currentSelectionRect)
            self.delegate?.selectionOverlayDidSelect(rect: screenRect)
        }
    }

    private func convertToScreenCoordinates(_ rect: NSRect) -> NSRect {
        guard let window = window else { return rect }
        let windowRect = convert(rect, to: nil)
        let screenRect = window.convertToScreen(windowRect)
        return screenRect
    }

    // MARK: - Keyboard Events

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { // ESC key
            delegate?.selectionOverlayDidCancel()
        } else {
            super.keyDown(with: event)
        }
    }
}
