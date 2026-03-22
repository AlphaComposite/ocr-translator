import SwiftUI

@MainActor
struct SettingsView: View {
    @Bindable var appState: AppState
    private let languageManager = LanguageManager.shared

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            settingsList
        }
    }

    private var header: some View {
        HStack {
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

            Color.clear
                .frame(width: 50)
        }
        .padding()
    }

    private var settingsList: some View {
        ScrollView {
            VStack(spacing: 0) {
                languageSettingsRow
                Divider()
            }
        }
    }

    private var languageSettingsRow: some View {
        Button {
            appState.currentScreen = .languageSettings
        } label: {
            HStack {
                Image(systemName: "globe")
                    .foregroundStyle(.blue)
                    .font(.system(size: 20))

                VStack(alignment: .leading, spacing: 2) {
                    Text("Languages")
                        .foregroundStyle(.primary)
                    Text(languageSummary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
            .padding()
        }
        .buttonStyle(.plain)
    }

    private var languageSummary: String {
        let names = languageManager.displayNames(for: appState.selectedLanguages)
        if names.isEmpty {
            return "None selected"
        } else if names.count <= 3 {
            return names.joined(separator: ", ")
        } else {
            return "\(names.prefix(2).joined(separator: ", ")) + \(names.count - 2) more"
        }
    }
}

#Preview {
    SettingsView(appState: AppState())
        .frame(width: 380, height: 480)
}
