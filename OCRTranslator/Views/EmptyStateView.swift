import SwiftUI

@MainActor
struct EmptyStateView: View {
    var onOpenSettings: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Spacer()

            Image(systemName: "text.viewfinder")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)

            Text("Ready to Capture")
                .font(.headline)

            Text("Press \u{2318}\u{21E7}O to select a screen region for OCR and translation.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            Spacer()

            Button("Open Settings") {
                onOpenSettings()
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
    }
}

#Preview {
    EmptyStateView(onOpenSettings: {})
        .frame(width: 380, height: 480)
}
