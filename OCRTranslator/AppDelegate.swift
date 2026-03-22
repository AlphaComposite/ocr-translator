import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private let appState = AppState()
    private let hotkeyManager = HotkeyManager()
    private let selectionOverlay = SelectionOverlay()

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupStatusItem()
        setupPopover()
        setupHotkey()
        checkScreenCapturePermission()
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        checkScreenCapturePermission()
    }

    // MARK: - Status Item

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        guard let button = statusItem?.button else { return }

        updateStatusIcon()

        button.action = #selector(handleStatusItemClick(_:))
        button.target = self
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    @objc private func handleStatusItemClick(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else { return }

        if event.type == .rightMouseUp {
            showContextMenu()
        } else {
            togglePopover()
        }
    }

    private func updateStatusIcon() {
        guard let button = statusItem?.button else { return }

        let image = createStatusDotImage(color: statusColorForAppState())
        button.image = image
    }

    private func statusColorForAppState() -> NSColor {
        switch appState.statusColor {
        case .green:
            return .systemGreen
        case .gray:
            return .systemGray
        case .red:
            return .systemRed
        }
    }

    private func createStatusDotImage(color: NSColor) -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: false) { rect in
            let dotSize: CGFloat = 8
            let dotRect = NSRect(
                x: (rect.width - dotSize) / 2,
                y: (rect.height - dotSize) / 2,
                width: dotSize,
                height: dotSize
            )

            let path = NSBezierPath(ovalIn: dotRect)
            color.setFill()
            path.fill()

            return true
        }
        image.isTemplate = false
        return image
    }

    // MARK: - Popover

    private func setupPopover() {
        popover = NSPopover()
        popover?.contentSize = NSSize(width: 380, height: 480)
        popover?.behavior = .transient
        popover?.contentViewController = NSHostingController(rootView: MainPopoverView(appState: appState))
    }

    private func togglePopover() {
        guard let popover = popover, let button = statusItem?.button else { return }

        if popover.isShown {
            popover.performClose(nil)
            appState.isPopoverShown = false
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            appState.isPopoverShown = true
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    // MARK: - Context Menu

    private func showContextMenu() {
        let menu = NSMenu()

        let settingsItem = NSMenuItem(
            title: "Settings...",
            action: #selector(openSettings),
            keyEquivalent: ","
        )
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "Quit OCR Translator",
            action: #selector(quitApp),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem?.menu = menu
        statusItem?.button?.performClick(nil)
        statusItem?.menu = nil
    }

    @objc private func openSettings() {
        appState.currentScreen = .settings
        if popover?.isShown != true {
            togglePopover()
        }
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }

    // MARK: - Hotkey

    private func setupHotkey() {
        hotkeyManager.register { [weak self] in
            self?.handleHotkeyTriggered()
        }
    }

    private func handleHotkeyTriggered() {
        guard CaptureService.hasScreenCapturePermission() else {
            appState.currentScreen = .permissionError
            if popover?.isShown != true {
                togglePopover()
            }
            return
        }

        appState.status = .capturing

        selectionOverlay.show(
            onCapture: { [weak self] image in
                self?.handleCaptureComplete(image: image)
            },
            onCancel: { [weak self] in
                self?.handleCaptureCancelled()
            }
        )
    }

    private func handleCaptureComplete(image: CGImage) {
        appState.lastCapturedImage = image
        appState.status = .processingOCR

        Task {
            do {
                let result = try await OCRRouter.shared.recognizeText(
                    in: image,
                    languages: appState.selectedLanguages
                )
                appState.lastOCRResult = result
                appState.status = .ready
                appState.currentScreen = .result

                if popover?.isShown != true {
                    togglePopover()
                }
            } catch {
                appState.status = .error(error.localizedDescription)
                appState.currentScreen = .permissionError

                if popover?.isShown != true {
                    togglePopover()
                }
            }
        }
    }

    private func handleCaptureCancelled() {
        appState.status = appState.isConfigured ? .ready : .unconfigured
    }

    // MARK: - Permissions

    private func checkScreenCapturePermission() {
        if !CaptureService.hasScreenCapturePermission() {
            CaptureService.requestScreenCapturePermission()
        }
    }

    func openScreenRecordingSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }
}
