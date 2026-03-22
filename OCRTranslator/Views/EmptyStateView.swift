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

            Text("Welcome to OCR Translator")
                .font(.headline)

            Text("Get started by configuring the app in Settings.")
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
