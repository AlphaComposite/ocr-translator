import SwiftUI
import AppKit

struct ResultView: View {
    let ocrResult: OCRResult
    let translationResult: TranslationResult?

    @State private var showCopiedOCR = false
    @State private var showCopiedTranslation = false

    var body: some View {
        VStack(spacing: 12) {
            // Backend badges row
            badgesRow
                .padding(.horizontal)
                .padding(.top, 12)

            if ocrResult.isEmpty {
                emptyState
            } else {
                ScrollView {
                    VStack(spacing: 16) {
                        // Original text section
                        originalTextSection

                        // Translation section (if available)
                        if let translation = translationResult {
                            translationSection(translation)
                        }
                    }
                    .padding(.horizontal)
                }

                // Copy buttons
                copyButtonsSection
                    .padding(.horizontal)
                    .padding(.bottom, 12)
            }
        }
    }

    private var badgesRow: some View {
        HStack(spacing: 8) {
            // OCR backend badge
            ocrBadge

            // Translation provider badge
            if let translation = translationResult {
                providerBadge(translation.provider)
            }

            Spacer()

            // Detected language
            if let language = ocrResult.detectedLanguage {
                Text(language.uppercased())
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var ocrBadge: some View {
        Text(ocrResult.backendUsed.rawValue)
            .font(.caption)
            .fontWeight(.medium)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(ocrBadgeColor.opacity(0.15))
            .foregroundStyle(ocrBadgeColor)
            .clipShape(Capsule())
    }

    private func providerBadge(_ provider: String) -> some View {
        Text(provider)
            .font(.caption)
            .fontWeight(.medium)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Color.purple.opacity(0.15))
            .foregroundStyle(.purple)
            .clipShape(Capsule())
    }

    private var ocrBadgeColor: Color {
        switch ocrResult.backendUsed {
        case .appleVision:
            return .blue
        case .googleVision:
            return .green
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Spacer()

            Image(systemName: "text.magnifyingglass")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)

            Text("No text recognized")
                .font(.headline)
                .foregroundStyle(.secondary)

            Text("Try capturing a different area with visible text")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)

            Spacer()
        }
        .padding()
    }

    private var originalTextSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Original Text")
                .font(.caption)
                .foregroundStyle(.secondary)

            ScrollView {
                Text(ocrResult.text)
                    .font(.body)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
            }
            .frame(maxHeight: 120)
            .background(Color(nsColor: .textBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }

    private func translationSection(_ translation: TranslationResult) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Translation")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Spacer()

                Text("→ \(languageName(for: translation.targetLanguage))")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }

            ScrollView {
                Text(translation.translatedText)
                    .font(.body)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
            }
            .frame(maxHeight: 150)
            .background(Color(nsColor: .textBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.accentColor.opacity(0.3), lineWidth: 1)
            )
        }
    }

    private var copyButtonsSection: some View {
        VStack(spacing: 8) {
            if translationResult != nil {
                // Two buttons when translation is available
                HStack(spacing: 8) {
                    Button {
                        copyOCRText()
                    } label: {
                        HStack {
                            Image(systemName: showCopiedOCR ? "checkmark" : "doc.on.doc")
                            Text(showCopiedOCR ? "Copied" : "Copy Original")
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.regular)

                    Button {
                        copyTranslation()
                    } label: {
                        HStack {
                            Image(systemName: showCopiedTranslation ? "checkmark" : "doc.on.doc")
                            Text(showCopiedTranslation ? "Copied" : "Copy Translation")
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.regular)
                }
            } else {
                // Single button when no translation
                Button {
                    copyOCRText()
                } label: {
                    HStack {
                        Image(systemName: showCopiedOCR ? "checkmark" : "doc.on.doc")
                        Text(showCopiedOCR ? "Copied!" : "Copy to Clipboard")
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
        }
    }

    private func copyOCRText() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(ocrResult.text, forType: .string)

        showCopiedOCR = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            showCopiedOCR = false
        }
    }

    private func copyTranslation() {
        guard let translation = translationResult else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(translation.translatedText, forType: .string)

        showCopiedTranslation = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            showCopiedTranslation = false
        }
    }

    private func languageName(for code: String) -> String {
        let locale = Locale(identifier: "en")
        return locale.localizedString(forLanguageCode: code) ?? code
    }
}

#Preview("With Translation") {
    ResultView(
        ocrResult: OCRResult(
            text: "Bonjour, le monde!\nCeci est un texte d'exemple.",
            confidence: 0.95,
            backendUsed: .appleVision,
            detectedLanguage: "fr"
        ),
        translationResult: TranslationResult(
            translatedText: "Hello, world!\nThis is sample text.",
            provider: "OpenAI",
            sourceLanguage: "fr",
            targetLanguage: "en"
        )
    )
    .frame(width: 380, height: 400)
}

#Preview("OCR Only") {
    ResultView(
        ocrResult: OCRResult(
            text: "Hello, World!\nThis is some sample text.",
            confidence: 0.95,
            backendUsed: .appleVision,
            detectedLanguage: "en"
        ),
        translationResult: nil
    )
    .frame(width: 380, height: 400)
}

#Preview("Empty") {
    ResultView(
        ocrResult: OCRResult(
            text: "",
            confidence: 0,
            backendUsed: .appleVision,
            detectedLanguage: nil
        ),
        translationResult: nil
    )
    .frame(width: 380, height: 400)
}
