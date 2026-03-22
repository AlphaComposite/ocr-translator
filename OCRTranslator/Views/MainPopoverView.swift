import SwiftUI

@MainActor
struct MainPopoverView: View {
    @Bindable var appState: AppState

    var body: some View {
        VStack(spacing: 0) {
            header

            Divider()

            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            Divider()

            footer
        }
        .frame(width: 380, height: 480)
    }

    private var header: some View {
        HStack {
            Text("OCR Translator")
                .font(.headline)

            Spacer()

            Button {
                appState.currentScreen = .settings
            } label: {
                Image(systemName: "gear")
            }
            .buttonStyle(.borderless)
        }
        .padding()
    }

    @ViewBuilder
    private var content: some View {
        switch appState.currentScreen {
        case .empty:
            EmptyStateView {
                appState.currentScreen = .settings
            }
        case .result:
            Text("Result view placeholder")
                .foregroundStyle(.secondary)
        case .settings:
            VStack {
                Text("Settings placeholder")
                    .foregroundStyle(.secondary)

                Button("Back") {
                    appState.currentScreen = .empty
                }
                .buttonStyle(.borderless)
            }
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
                .fill(.green)
                .frame(width: 8, height: 8)

            Text("Ready")
                .font(.caption)
                .foregroundStyle(.secondary)

            Spacer()

            Text("v1.0")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding()
    }
}

#Preview {
    MainPopoverView(appState: AppState())
}
