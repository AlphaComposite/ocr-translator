import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private var onboardingWindow: NSWindow?
    private let appState = AppState()
    private let hotkeyManager = HotkeyManager()
    private let selectionOverlay = SelectionOverlay()
    private let translationService = OpenAITranslationService()
    private var lastSelectionRect: CGRect = .zero

    func applicationDidFinishLaunching(_ notification: Notification) {
        SecureKeyStore.migrateFromKeychainIfNeeded()
        setupStatusItem()
        setupPopover()
        setupHotkey()
        checkFirstRunOnboarding()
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
        let config = NSImage.SymbolConfiguration(pointSize: 16, weight: .regular)
        let image = NSImage(systemSymbolName: "scope", accessibilityDescription: "OCR Translator")!
            .withSymbolConfiguration(config)!
        image.isTemplate = true
        return image
    }

    // MARK: - Popover

    private func setupPopover() {
        popover = NSPopover()
        let hostingController = NSHostingController(rootView: MainPopoverView(appState: appState))
        popover?.behavior = .transient
        popover?.contentViewController = hostingController
        popover?.contentSize = NSSize(width: 380, height: 380)
    }

    private func togglePopover() {
        guard let popover = popover, let button = statusItem?.button else { return }

        // Bring onboarding to front if it's still visible
        if onboardingWindow?.isVisible == true {
            onboardingWindow?.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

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
            let didGrantPermission = CaptureService.requestScreenCapturePermission()
            if !didGrantPermission {
                appState.currentScreen = .error(.screenRecordingPermission)
                showPopoverIfNeeded()
            }
            return
        }

        appState.status = .capturing

        selectionOverlay.show(
            onCapture: { [weak self] image, rect in
                self?.lastSelectionRect = rect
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
        appState.lastTranslationResult = nil

        // Animate thumbnail flying to menubar icon
        if let button = statusItem?.button,
           let buttonWindow = button.window {
            let buttonFrame = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
            let targetPoint = CGPoint(x: buttonFrame.midX, y: buttonFrame.midY)
            CaptureAnimator.shared.flyThumbnail(image: image, from: lastSelectionRect, to: targetPoint)
        }

        Task {
            do {
                // Empty array = auto-detect; specific code = manual language hint
                let ocrLanguages = appState.sourceLanguage == "auto" ? [] : [appState.sourceLanguage]
                let ocrResult = try await OCRRouter.shared.recognizeText(
                    in: image,
                    languages: ocrLanguages
                )
                appState.lastOCRResult = ocrResult

                // Only translate if there's text
                guard !ocrResult.text.isEmpty else {
                    appState.status = .ready
                    appState.currentScreen = .result
                    showPopoverIfNeeded()
                    return
                }

                // Start translation
                appState.status = .translating

                let sourceHint: String? = appState.sourceLanguage == "auto" ? nil : appState.sourceLanguage
                let translationResult = try await translationService.translate(
                    ocrResult.text,
                    from: sourceHint,
                    to: AppSettings.shared.targetLanguage
                )

                appState.lastTranslationResult = translationResult
                appState.status = .ready
                appState.currentScreen = .result

                // Auto-copy if enabled
                if AppSettings.shared.autoCopyTranslation {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(translationResult.translatedText, forType: .string)
                }

                showPopoverIfNeeded()

            } catch let error as TranslationError where error == .missingAPIKey {
                appState.status = .error("Add your OpenAI API key in Settings")
                appState.currentScreen = .error(.missingOpenAIKey)
                showPopoverIfNeeded()

            } catch {
                appState.status = .error(error.localizedDescription)
                appState.currentScreen = .error(.generic(error.localizedDescription))
                showPopoverIfNeeded()
            }
        }
    }

    private func showPopoverIfNeeded() {
        if popover?.isShown != true {
            togglePopover()
        }
    }

    private func handleCaptureCancelled() {
        appState.status = appState.isConfigured ? .ready : .unconfigured
    }
    func openScreenRecordingSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - Onboarding

    private func checkFirstRunOnboarding() {
        // Show onboarding if no OpenAI key is configured
        guard !SecureKeyStore.exists(service: SecureKeyStore.openAIKeyService) else { return }
        showOnboarding()
    }

    private func showOnboarding() {
        let onboardingView = OnboardingView(isPresented: Binding(
            get: { self.onboardingWindow != nil },
            set: { isPresented in
                if !isPresented {
                    self.dismissOnboarding()
                }
            }
        ))

        let hostingController = NSHostingController(rootView: onboardingView)

        let window = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 360, height: 400),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.contentViewController = hostingController
        window.center()
        window.level = .floating
        window.isReleasedWhenClosed = false

        onboardingWindow = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func dismissOnboarding() {
        onboardingWindow?.orderOut(nil)
        onboardingWindow = nil

        // Update app state if keys were added
        if SecureKeyStore.exists(service: SecureKeyStore.openAIKeyService) {
            appState.status = .ready
        }
    }
}
