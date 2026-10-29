import SwiftUI

@MainActor
struct SettingsView: View {
    @Bindable var appState: AppState
    private let languageManager = LanguageManager.shared

    // Local state for API key fields
    @State private var googleVisionKey: String = ""
    @State private var openAIKey: String = ""
    @State private var showCustomPrompt: Bool = false
    @State private var googleVisionKeySaveError: String?
    @State private var openAIKeySaveError: String?
    @State private var googleVisionKeySaved: Bool = false
    @State private var openAIKeySaved: Bool = false

    // Track whether the masked placeholder is loaded vs user-entered text
    @State private var googleVisionKeyIsPlaceholder: Bool = false

    @State private var hasProviderKey = false
    @State private var providerURL = AppSettings.shared.translationBaseURL
    @State private var providerModel = AppSettings.shared.translationModel

    private var editedProvider: TranslationProvider? {
        try? TranslationProvider(baseURL: providerURL, model: providerModel)
    }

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
        ("zh-Hans", "Chinese (Simplified)"),
        ("zh-Hant", "Chinese (Traditional)"),
        ("ja", "Japanese"),
        ("ko", "Korean"),
        ("uk", "Ukrainian"),
        ("ka", "Georgian"),
        ("et", "Estonian"),
        ("lv", "Latvian"),
        ("lt", "Lithuanian")
    ]

    var body: some View {
        settingsForm
            .onAppear {
                loadAPIKeyStates()
                refreshProviderKeyState()
            }
    }

    private var settingsForm: some View {
        ScrollView {
            VStack(spacing: 0) {
                    // TRANSLATION Section
                    settingsSection(title: "Translation", isFirst: true) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("OpenAI-compatible provider")
                                .font(.subheadline)
                            Text("API Base URL")
                                .font(.caption)
                            TextField("https://api.openai.com/v1", text: $providerURL)
                                .textFieldStyle(.roundedBorder)
                                .accessibilityLabel("API Base URL")
                            Text("Include the API prefix, such as /v1. Local servers can use http://localhost:port/v1.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text("Model ID")
                                .font(.caption)
                            TextField("gpt-4o-mini", text: $providerModel)
                                .textFieldStyle(.roundedBorder)
                                .accessibilityLabel("Model ID")
                            Text("API Key (optional for local servers)")
                                .font(.caption)
                            SecureField("Enter this provider's API key", text: $openAIKey)
                                .textFieldStyle(.roundedBorder)
                                .accessibilityLabel("Provider API Key")
                            if hasProviderKey {
                                HStack {
                                    Text("A key is saved for this endpoint.")
                                        .font(.caption)
                                    Button("Clear Key") { clearOpenAIKey() }
                                        .buttonStyle(.borderless)
                                }
                            }
                            Button("Save Provider") { saveOpenAIKey(openAIKey) }
                                .buttonStyle(.borderedProminent)
                            if let error = openAIKeySaveError {
                                Text(error).font(.caption).foregroundStyle(.red)
                            }
                            if openAIKeySaved {
                                Text("Provider saved").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .onChange(of: providerURL) { _, _ in
                            refreshProviderKeyState()
                            openAIKey = ""
                            openAIKeySaved = false
                            openAIKeySaveError = nil
                        }
                        .onChange(of: providerModel) { _, _ in
                            refreshProviderKeyState()
                            openAIKeySaved = false
                        }
                        .onChange(of: openAIKey) { _, value in
                            if !value.isEmpty { openAIKeySaved = false }
                        }

                        Divider().padding(.leading, 16)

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
                            .padding(.top, 8)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                    }

                    // GENERAL Section
                    settingsSection(title: "General") {
                        // Hotkey display (read-only)
                        HStack {
                            Text("Global Hotkey")
                            Spacer()
                            Text("\u{2318}\u{21E7}O")
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)

                        Divider().padding(.leading, 16)

                        // Target language picker
                        HStack {
                            Text("Target Language")
                            Spacer()
                            Picker("", selection: $targetLanguage) {
                                ForEach(targetLanguages, id: \.0) { code, name in
                                    Text(name).tag(code)
                                }
                            }
                            .labelsHidden()
                            .onChange(of: targetLanguage) { _, newValue in
                                AppSettings.shared.targetLanguage = newValue
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)

                        Divider().padding(.leading, 16)

                        // Auto-copy toggle
                        HStack {
                            Text("Auto-copy translation")
                            Spacer()
                            Toggle("", isOn: $autoCopyTranslation)
                                .labelsHidden()
                                .onChange(of: autoCopyTranslation) { _, newValue in
                                    AppSettings.shared.autoCopyTranslation = newValue
                                }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                    }

                    // OCR Section
                    settingsSection(title: "OCR") {
                        // Apple Vision recognition level
                        HStack {
                            Text("Recognition Level")
                            Spacer()
                            Picker("", selection: $recognitionLevel) {
                                Text("Fast").tag("fast")
                                Text("Accurate").tag("accurate")
                            }
                            .labelsHidden()
                            .onChange(of: recognitionLevel) { _, newValue in
                                AppSettings.shared.appleVisionRecognitionLevel = newValue
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)

                        Divider().padding(.leading, 16)

                        // Google Vision API key
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Google Vision API Key")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            HStack {
                                SecureField("Enter API key", text: $googleVisionKey)
                                    .textFieldStyle(.roundedBorder)
                                    .onChange(of: googleVisionKey) { _, _ in
                                        googleVisionKeyIsPlaceholder = false
                                    }
                                if !googleVisionKey.isEmpty && !googleVisionKeyIsPlaceholder {
                                    Button("Save") {
                                        saveGoogleVisionKey(googleVisionKey)
                                    }
                                    .buttonStyle(.borderless)
                                    .foregroundStyle(.blue)
                                }
                                if !googleVisionKey.isEmpty {
                                    Button("Clear") {
                                        clearGoogleVisionKey()
                                    }
                                    .buttonStyle(.borderless)
                                    .foregroundStyle(.red)
                                }
                            }
                            if let error = googleVisionKeySaveError {
                                Text(error)
                                    .font(.caption2)
                                    .foregroundStyle(.red)
                            }
                            if googleVisionKeySaved {
                                Text("Key saved")
                                    .font(.caption2)
                                    .foregroundStyle(.green)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)

                        Divider().padding(.leading, 16)

                        // Google Vision detection mode
                        HStack {
                            Text("Detection Mode")
                            Spacer()
                            Picker("", selection: $detectionMode) {
                                Text("Text Detection").tag("textDetection")
                                Text("Document Text Detection").tag("documentTextDetection")
                            }
                            .labelsHidden()
                            .onChange(of: detectionMode) { _, newValue in
                                AppSettings.shared.googleVisionDetectionMode = newValue
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)

                    }
            }
            .padding(.bottom, 16)
        }
        .defaultScrollAnchor(.top, for: .alignment)
        .contentMargins(.top, 0, for: .scrollContent)
        .clipped()
    }

    private func settingsSection<Content: View>(title: String, isFirst: Bool = false, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 16)
                .padding(.top, isFirst ? 2 : 16)
                .padding(.bottom, 6)
            VStack(spacing: 0) {
                content()
            }
            .background(Color(NSColor.controlBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .padding(.horizontal, 12)
        }
    }

    // MARK: - API Key Management

    private func loadAPIKeyStates() {
        // Load masked state for API keys (we don't show actual keys)
        if SecureKeyStore.exists(service: SecureKeyStore.googleVisionKeyService) {
            googleVisionKey = "????????????????"
            googleVisionKeyIsPlaceholder = true
        }
    }

    private func saveGoogleVisionKey(_ key: String) {
        guard !key.isEmpty else { return }
        do {
            try SecureKeyStore.save(key: key, service: SecureKeyStore.googleVisionKeyService)
            googleVisionKeyIsPlaceholder = true
            googleVisionKeySaveError = nil
            googleVisionKeySaved = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { googleVisionKeySaved = false }
        } catch {
            googleVisionKeySaveError = error.localizedDescription
        }
    }

    private func clearGoogleVisionKey() {
        try? SecureKeyStore.delete(service: SecureKeyStore.googleVisionKeyService)
        googleVisionKey = ""
        googleVisionKeyIsPlaceholder = false
        googleVisionKeySaveError = nil
    }

    private func refreshProviderKeyState() {
        hasProviderKey = editedProvider.map { SecureKeyStore.exists(service: $0.keyService) } ?? false
    }

    private func saveOpenAIKey(_ key: String) {
        do {
            let provider = try TranslationProvider(baseURL: providerURL, model: providerModel)
            let key = key.trimmingCharacters(in: .whitespacesAndNewlines)
            if !key.isEmpty {
                try SecureKeyStore.save(key: key, service: provider.keyService)
            }
            AppSettings.shared.translationBaseURL = provider.baseURL.absoluteString
            AppSettings.shared.translationModel = provider.model
            openAIKey = ""
            openAIKeySaveError = nil
            openAIKeySaved = true
            refreshProviderKeyState()
            appState.status = .ready
        } catch {
            openAIKeySaved = false
            openAIKeySaveError = error.localizedDescription
        }
    }

    private func clearOpenAIKey() {
        do {
            guard let provider = editedProvider else { return }
            try SecureKeyStore.delete(service: provider.keyService)
            refreshProviderKeyState()
            openAIKey = ""
            openAIKeySaveError = nil
            openAIKeySaved = false
        } catch {
            openAIKeySaveError = error.localizedDescription
        }
    }
}

#Preview {
    SettingsView(appState: AppState())
        .frame(width: 380, height: 480)
}
