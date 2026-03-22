import AppKit
import HotKey

@MainActor
final class HotkeyManager {
    private var hotKey: HotKey?
    private var onTrigger: (() -> Void)?

    func register(onTrigger: @escaping () -> Void) {
        self.onTrigger = onTrigger

        hotKey = HotKey(key: .o, modifiers: [.command, .shift])
        hotKey?.keyDownHandler = { [weak self] in
            self?.onTrigger?()
        }
    }

    func unregister() {
        hotKey = nil
        onTrigger = nil
    }
}
