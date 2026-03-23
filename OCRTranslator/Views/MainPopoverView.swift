import SwiftUI

@MainActor
struct MainPopoverView: View {
    @Bindable var appState: AppState
    @State private var isPulsing: Bool = false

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
        .frame(width: 380, height: 480)
    }

    private var header: some View {
        HStack {
            switch appState.currentScreen {
            case .empty, .result:
                Text("OCR Translator")
                    .font(.headline)
                Spacer()
                Button {
                    appState.currentScreen = .settings
                } label: {
                    Image(systemName: "gear")
                }
                .buttonStyle(.borderless)
            case .settings:
                Button {
                    appState.currentScreen = .empty
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                        Text("Back")
                    }
                }
                .buttonStyle(.borderless)
                Spacer()
                Text("Settings")
                    .font(.headline)
                Spacer()
                Color.clear.frame(width: 50)
            case .languageSettings:
                Button {
                    appState.currentScreen = .settings
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                        Text("Back")
                    }
                }
                .buttonStyle(.borderless)
                Spacer()
                Text("OCR Languages")
                    .font(.headline)
                Spacer()
                Color.clear.frame(width: 50)
            case .permissionError:
                Text("OCR Translator")
                    .font(.headline)
                Spacer()
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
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
        case .languageSettings:
            LanguageSettingsView(appState: appState)
        case .permissionError:
            ErrorStateView {
                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
                    NSWorkspace.shared.open(url)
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
