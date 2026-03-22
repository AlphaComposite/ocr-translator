import SwiftUI

@MainActor
struct LanguageSettingsView: View {
    @Bindable var appState: AppState
    private let languageManager = LanguageManager.shared

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            languageList
        }
    }

    private var header: some View {
        HStack {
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

            Text("Languages")
                .font(.headline)

            Spacer()

            Text("\(appState.selectedLanguages.count) selected")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding()
    }

    private var languageList: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(languageManager.supportedLanguages) { language in
                    LanguageRow(
                        language: language,
                        isSelected: appState.selectedLanguages.contains(language.code),
                        onToggle: { toggleLanguage(language.code) }
                    )
                    Divider()
                        .padding(.leading, 44)
                }
            }
        }
    }

    private func toggleLanguage(_ code: String) {
        if appState.selectedLanguages.contains(code) {
            if appState.selectedLanguages.count > 1 {
                appState.selectedLanguages.removeAll { $0 == code }
            }
        } else {
            appState.selectedLanguages.append(code)
        }
    }
}

private struct LanguageRow: View {
    let language: SupportedLanguage
    let isSelected: Bool
    let onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            HStack {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isSelected ? .blue : .secondary)
                    .font(.system(size: 20))

                VStack(alignment: .leading, spacing: 2) {
                    Text(language.name)
                        .foregroundStyle(.primary)
                    Text(language.nativeName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()
            }
            .contentShape(Rectangle())
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    LanguageSettingsView(appState: AppState())
        .frame(width: 380, height: 480)
}
