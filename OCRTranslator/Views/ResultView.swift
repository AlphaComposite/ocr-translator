import SwiftUI
import AppKit

struct ResultView: View {
    let ocrResult: OCRResult
    @State private var showCopiedFeedback = false

    var body: some View {
        VStack(spacing: 16) {
            // Backend badge
            HStack {
                backendBadge
                Spacer()
                if let language = ocrResult.detectedLanguage {
                    Text(language.uppercased())
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal)
            .padding(.top, 12)

            if ocrResult.isEmpty {
                emptyState
            } else {
                textContent
            }

            // Copy button
            if !ocrResult.isEmpty {
                copyButton
                    .padding(.horizontal)
                    .padding(.bottom, 12)
            }
        }
    }

    private var backendBadge: some View {
        Text(ocrResult.backendUsed.rawValue)
            .font(.caption)
            .fontWeight(.medium)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(badgeColor.opacity(0.15))
            .foregroundStyle(badgeColor)
            .clipShape(Capsule())
    }

    private var badgeColor: Color {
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

    private var textContent: some View {
        ScrollView {
            Text(ocrResult.text)
                .font(.system(.body, design: .monospaced))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
        }
        .background(Color(nsColor: .textBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .padding(.horizontal)
    }

    private var copyButton: some View {
        Button {
            copyToClipboard()
        } label: {
            HStack {
                Image(systemName: showCopiedFeedback ? "checkmark" : "doc.on.doc")
                Text(showCopiedFeedback ? "Copied!" : "Copy to Clipboard")
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
    }

    private func copyToClipboard() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(ocrResult.text, forType: .string)

        showCopiedFeedback = true

        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            showCopiedFeedback = false
        }
    }
}

#Preview("With Text") {
    ResultView(ocrResult: OCRResult(
        text: "Hello, World!\nThis is some sample text that was recognized.",
        confidence: 0.95,
        backendUsed: .appleVision,
        detectedLanguage: "en"
    ))
    .frame(width: 380, height: 400)
}

#Preview("Empty") {
    ResultView(ocrResult: OCRResult(
        text: "",
        confidence: 0,
        backendUsed: .appleVision,
        detectedLanguage: nil
    ))
    .frame(width: 380, height: 400)
}
