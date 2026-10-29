import SwiftUI

@MainActor
struct MainPopoverView: View {
    @Bindable var appState: AppState
    @State private var isPulsing: Bool = false

    private let popoverWidth: CGFloat = 380
    var height: CGFloat = 380

    var body: some View {
        VStack(spacing: 0) {
            header

            Divider()

            content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .clipped()

            Divider()

            footer
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .frame(width: popoverWidth, height: height, alignment: .top)
    }

    @ViewBuilder
    private var header: some View {
        switch appState.currentScreen {
        case .settings:
            compactHeader(title: "Settings") {
                appState.currentScreen = .empty
            }
        default:
            standardHeader
        }
    }

    private var standardHeader: some View {
        HStack {
            switch appState.currentScreen {
            case .empty, .result:
                Text("OCR Translator")
                    .font(.headline)
                Spacer()
                Picker("", selection: $appState.sourceLanguage) {
                    Text("Auto-detect").tag("auto")
                    Divider()
                    ForEach(LanguageManager.shared.supportedLanguages) { lang in
                        Text(lang.name).tag(lang.code)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .frame(maxWidth: 140)
                Button {
                    appState.currentScreen = .settings
                } label: {
                    Image(systemName: "gear")
                }
                .buttonStyle(.borderless)
            case .error:
                Text("OCR Translator")
                    .font(.headline)
                    Spacer()
            case .settings:
                EmptyView()
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private func compactHeader(title: String, backAction: @escaping () -> Void) -> some View {
        ZStack {
            Text(title)
                .font(.headline)

            HStack {
                Button(action: backAction) {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                        Text("Back")
                    }
                }
                .buttonStyle(.borderless)

                Spacer()
            }
        }
        .frame(height: 28)
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private var content: some View {
        switch appState.currentScreen {
        case .empty:
            EmptyStateView {
                appState.currentScreen = .settings
            }
        case .result:
            if let result = appState.lastOCRResult {
                ResultView(ocrResult: result, translationResult: appState.lastTranslationResult)
            } else {
                Text("No OCR result available")
                    .foregroundStyle(.secondary)
            }
        case .settings:
            SettingsView(appState: appState)
        case .error(let details):
            ErrorStateView(
                title: details.title,
                message: details.message,
                buttonTitle: details.buttonTitle
            ) {
                if details.opensScreenRecordingSettings {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
                        NSWorkspace.shared.open(url)
                    }
                } else if details.buttonTitle == "Open Settings" {
                    appState.currentScreen = .settings
                } else {
                    appState.currentScreen = .empty
                }
            }
        }
    }

    private var footer: some View {
        HStack {
            Circle()
                .fill(statusColor)
                .frame(width: 8, height: 8)
                .scaleEffect(isPulsing ? 1.4 : 1.0)
                .animation(
                    isPulsing
                        ? .easeInOut(duration: 0.6).repeatForever(autoreverses: true)
                        : .default,
                    value: isPulsing
                )
                .onChange(of: appState.status) { _, newStatus in
                    switch newStatus {
                    case .capturing, .processingOCR, .translating:
                        isPulsing = true
                    default:
                        isPulsing = false
                    }
                }

            Text(statusText)
                .font(.caption)
                .foregroundStyle(.secondary)

            Spacer()

            Button("Quit") { NSApp.terminate(nil) }
                .buttonStyle(.borderless)
                .keyboardShortcut("q")
                .help("Quit OCR Translator")

            Text("v1.0")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding()
    }

    private var statusColor: Color {
        switch appState.status {
        case .ready:
            return .green
        case .capturing:
            return .blue
        case .processingOCR:
            return .orange
        case .translating:
            return .purple
        case .unconfigured:
            return .gray
        case .error:
            return .red
        }
    }

    private var statusText: String {
        switch appState.status {
        case .ready:
            return "Ready"
        case .capturing:
            return "Capturing..."
        case .processingOCR:
            return "Processing OCR..."
        case .translating:
            return "Translating..."
        case .unconfigured:
            return "Not configured"
        case .error(let message):
            return message
        }
    }
}

#Preview {
    MainPopoverView(appState: AppState())
}
