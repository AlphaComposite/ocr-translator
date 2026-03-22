import SwiftUI

@MainActor
struct SettingsView: View {
    @Bindable var appState: AppState
    private let languageManager = LanguageManager.shared

    // Local state for API key fields
    @State private var googleVisionKey: String = ""
    @State private var openAIKey: String = ""
    @State private var showCustomPrompt: Bool = false

    // Settings bindings
    @State private var targetLanguage: String = AppSettings.shared.targetLanguage
    @State private var autoCopyTranslation: Bool = AppSettings.shared.autoCopyTranslation
    @State private var recognitionLevel: String = AppSettings.shared.appleVisionRecognitionLevel
    @State private var detectionMode: String = AppSettings.shared.googleVisionDetectionMode
    @State private var customPrompt: String = AppSettings.shared.customTranslationPrompt
    @State private var useCustomPrompt: Bool = AppSettings.shared.useCustomTranslationPrompt

    private let targetLanguages = [
        ("en", "English"),
        ("es", "Spanish"),
        ("fr", "French"),
        ("de", "German"),
        ("ru", "Russian"),
        ("zh", "Chinese"),
        ("ja", "Japanese"),
        ("ko", "Korean"),
        ("uk", "Ukrainian"),
        ("ka", "Georgian"),
        ("et", "Estonian"),
        ("lv", "Latvian"),
        ("lt", "Lithuanian")
    ]

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            settingsForm
        }
        .onAppear {
            loadAPIKeyStates()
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

    private var settingsForm: some View {
        Form {
            // GENERAL Section
            Section {
                // Hotkey display (read-only)
                LabeledContent {
                    Text("⌘⇧O")
                        .foregroundStyle(.secondary)
                } label: {
                    Text("Global Hotkey")
                }

                // Target language picker
                Picker("Target Language", selection: $targetLanguage) {
                    ForEach(targetLanguages, id: \.0) { code, name in
                        Text(name).tag(code)
                    }
                }
                .onChange(of: targetLanguage) { _, newValue in
                    AppSettings.shared.targetLanguage = newValue
                }

                // Auto-copy toggle
                Toggle("Auto-copy translation", isOn: $autoCopyTranslation)
                    .onChange(of: autoCopyTranslation) { _, newValue in
                        AppSettings.shared.autoCopyTranslation = newValue
                    }
            } header: {
                Text("General")
                    .font(.subheadline)
                    .fontWeight(.semibold)
            }

            // OCR Section
            Section {
                // Apple Vision recognition level
                Picker("Recognition Level", selection: $recognitionLevel) {
                    Text("Fast").tag("fast")
                    Text("Accurate").tag("accurate")
                }
                .onChange(of: recognitionLevel) { _, newValue in
                    AppSettings.shared.appleVisionRecognitionLevel = newValue
                }

                // Google Vision API key
                VStack(alignment: .leading, spacing: 4) {
                    Text("Google Vision API Key")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    HStack {
                        SecureField("Enter API key", text: $googleVisionKey)
                            .textFieldStyle(.roundedBorder)
                        if !googleVisionKey.isEmpty {
                            Button("Clear") {
                                clearGoogleVisionKey()
                            }
                            .buttonStyle(.borderless)
                            .foregroundStyle(.red)
                        }
                    }
                }
                .onChange(of: googleVisionKey) { _, newValue in
                    saveGoogleVisionKey(newValue)
                }

                // Google Vision detection mode
                Picker("Detection Mode", selection: $detectionMode) {
                    Text("Text Detection").tag("textDetection")
                    Text("Document Text Detection").tag("documentTextDetection")
                }
                .onChange(of: detectionMode) { _, newValue in
                    AppSettings.shared.googleVisionDetectionMode = newValue
                }

                // Language settings
                Button {
                    appState.currentScreen = .languageSettings
                } label: {
                    HStack {
                        Text("OCR Languages")
                        Spacer()
                        Text(languageSummary)
                            .foregroundStyle(.secondary)
                        Image(systemName: "chevron.right")
                            .foregroundStyle(.tertiary)
                    }
                }
                .buttonStyle(.plain)
            } header: {
                Text("OCR")
                    .font(.subheadline)
                    .fontWeight(.semibold)
            }

            // TRANSLATION Section
            Section {
                // OpenAI API key
                VStack(alignment: .leading, spacing: 4) {
                    Text("OpenAI API Key")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    HStack {
                        SecureField("Enter API key", text: $openAIKey)
                            .textFieldStyle(.roundedBorder)
                        if !openAIKey.isEmpty {
                            Button("Clear") {
                                clearOpenAIKey()
                            }
                            .buttonStyle(.borderless)
                            .foregroundStyle(.red)
                        }
                    }
                }
                .onChange(of: openAIKey) { _, newValue in
                    saveOpenAIKey(newValue)
                }

                // Custom system prompt
                DisclosureGroup("Custom System Prompt", isExpanded: $showCustomPrompt) {
                    VStack(alignment: .leading, spacing: 8) {
                        Toggle("Use custom prompt", isOn: $useCustomPrompt)
                            .onChange(of: useCustomPrompt) { _, newValue in
                                AppSettings.shared.useCustomTranslationPrompt = newValue
                            }

                        if useCustomPrompt {
                            TextEditor(text: $customPrompt)
                                .font(.system(.body, design: .monospaced))
                                .frame(minHeight: 80)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 4)
                                        .stroke(Color.secondary.opacity(0.3), lineWidth: 1)
                                )
                                .onChange(of: customPrompt) { _, newValue in
                                    AppSettings.shared.customTranslationPrompt = newValue
                                }
                        }
                    }
                }
            } header: {
                Text("Translation")
                    .font(.subheadline)
                    .fontWeight(.semibold)
            }
        }
        .formStyle(.grouped)
        .padding(.top, -20)
    }

    private var languageSummary: String {
        let names = languageManager.displayNames(for: appState.selectedLanguages)
        if names.isEmpty {
            return "None selected"
        } else if names.count <= 2 {
            return names.joined(separator: ", ")
        } else {
            return "\(names.prefix(2).joined(separator: ", ")) +\(names.count - 2)"
        }
    }

    // MARK: - API Key Management

    private func loadAPIKeyStates() {
        // Load masked state for API keys (we don't show actual keys)
        if KeychainHelper.exists(service: KeychainHelper.googleVisionKeyService) {
            googleVisionKey = "••••••••••••••••"
        }
        if KeychainHelper.exists(service: KeychainHelper.openAIKeyService) {
            openAIKey = "••••••••••••••••"
        }
    }

    private func saveGoogleVisionKey(_ key: String) {
        guard !key.isEmpty && !key.hasPrefix("•") else { return }
        try? KeychainHelper.save(key: key, service: KeychainHelper.googleVisionKeyService)
    }

    private func clearGoogleVisionKey() {
        try? KeychainHelper.delete(service: KeychainHelper.googleVisionKeyService)
        googleVisionKey = ""
    }

    private func saveOpenAIKey(_ key: String) {
        guard !key.isEmpty && !key.hasPrefix("•") else { return }
        try? KeychainHelper.save(key: key, service: KeychainHelper.openAIKeyService)
    }

    private func clearOpenAIKey() {
        try? KeychainHelper.delete(service: KeychainHelper.openAIKeyService)
        openAIKey = ""
    }
}

#Preview {
    SettingsView(appState: AppState())
        .frame(width: 380, height: 480)
}
