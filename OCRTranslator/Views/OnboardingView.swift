import SwiftUI

@MainActor
struct OnboardingView: View {
    @Binding var isPresented: Bool
    @State private var openAIKey: String = ""
    @State private var googleVisionKey: String = ""

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "doc.viewfinder")
                .font(.system(size: 48))
                .foregroundStyle(.tint)

            Text("Welcome to OCR Translator")
                .font(.title2)
                .fontWeight(.semibold)

            Text("Add your API keys to get started. You can update these anytime in Settings.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            VStack(alignment: .leading, spacing: 8) {
                Text("OpenAI API Key")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                SecureField("sk-...", text: $openAIKey)
                    .textFieldStyle(.roundedBorder)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Google Vision API Key (optional)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                SecureField("AIza...", text: $googleVisionKey)
                    .textFieldStyle(.roundedBorder)
            }

            Button("Get Started") {
                saveKeys()
                isPresented = false
            }
            .buttonStyle(.borderedProminent)
            .disabled(openAIKey.isEmpty)

            Button("Skip for now") {
                isPresented = false
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.secondary)
        }
        .padding(32)
        .frame(width: 360)
    }

    private func saveKeys() {
        if !openAIKey.isEmpty {
            try? KeychainHelper.save(key: openAIKey, service: KeychainHelper.openAIKeyService)
        }
        if !googleVisionKey.isEmpty {
            try? KeychainHelper.save(key: googleVisionKey, service: KeychainHelper.googleVisionKeyService)
        }
    }
}

#Preview {
    OnboardingView(isPresented: .constant(true))
}
