import Foundation
import CryptoKit

/// The API root includes the provider's version prefix (for example /v1).
struct TranslationProvider: Sendable {
    let baseURL: URL
    let model: String

    init(baseURL: String, model: String) throws {
        let value = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var components = URLComponents(string: value),
              let host = components.host, !host.isEmpty,
              components.user == nil, components.password == nil,
              components.query == nil, components.fragment == nil,
              components.scheme == "https" ||
                (components.scheme == "http" && ["localhost", "127.0.0.1", "[::1]"].contains(host)),
              components.url != nil else {
            throw TranslationError.apiError("Enter an HTTPS API base URL, or HTTP for localhost. Do not include credentials, a query, or a fragment.")
        }
        let model = model.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !model.isEmpty else {
            throw TranslationError.apiError("Enter a model ID from your provider.")
        }
        components.path = components.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if !components.path.isEmpty { components.path = "/" + components.path }
        let url = components.url!
        self.baseURL = url.path.hasSuffix("/chat/completions")
            ? url.deletingLastPathComponent().deletingLastPathComponent()
            : url
        self.model = model
    }

    var endpoint: URL { baseURL.appendingPathComponent("chat/completions") }

    var keyService: String {
        // Keep the existing OpenAI key; isolate credentials for other API roots.
        let root = baseURL.absoluteString.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if root == "https://api.openai.com/v1" { return SecureKeyStore.openAIKeyService }
        let digest = SHA256.hash(data: Data(root.utf8)).map { String(format: "%02x", $0) }.joined()
        return "com.openclaw.OCRTranslator.provider." + digest
    }
}

/// Translation through the OpenAI-compatible Chat Completions API.
final class OpenAITranslationService: TranslationService, Sendable {
    private let session: URLSession

    init(session: URLSession = .shared) { self.session = session }

    func translate(_ text: String, from sourceLang: String?, to targetLang: String) async throws -> TranslationResult {
        let (provider, systemPrompt) = try await MainActor.run {
            let settings = AppSettings.shared
            return (try TranslationProvider(baseURL: settings.translationBaseURL, model: settings.translationModel),
                    buildSystemPrompt(targetLang: targetLang))
        }
        let apiKey: String
        do {
            apiKey = try SecureKeyStore.retrieve(service: provider.keyService)
        } catch SecureKeyStore.StoreError.itemNotFound {
            apiKey = "" // Local OpenAI-compatible servers may not require authentication.
        }

        // Create request body
        let requestBody: [String: Any] = [
            "model": provider.model,
            "messages": [
                ["role": "system", "content": systemPrompt],
                ["role": "user", "content": text]
            ]
        ]

        var request = URLRequest(url: provider.endpoint)
        request.httpMethod = "POST"
        if !apiKey.isEmpty {
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)

        let (data, response) = try await session.data(for: request, delegate: NoProviderRedirects())

        guard let httpResponse = response as? HTTPURLResponse else {
            throw TranslationError.translationFailed
        }

        guard (200..<300).contains(httpResponse.statusCode) else {
            if let errorResponse = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let error = errorResponse["error"] as? [String: Any],
               let message = error["message"] as? String {
                throw TranslationError.apiError(message)
            }
            throw TranslationError.apiError("HTTP \(httpResponse.statusCode)")
        }

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = json["choices"] as? [[String: Any]],
              let firstChoice = choices.first,
              let message = firstChoice["message"] as? [String: Any],
              let translatedText = message["content"] as? String else {
            throw TranslationError.translationFailed
        }

        return TranslationResult(
            translatedText: translatedText.trimmingCharacters(in: .whitespacesAndNewlines),
            provider: provider.baseURL.host ?? "OpenAI-compatible",
            sourceLanguage: sourceLang,
            targetLanguage: targetLang
        )
    }

    @MainActor
    private func buildSystemPrompt(targetLang: String) -> String {
        let settings = AppSettings.shared
        if settings.useCustomTranslationPrompt && !settings.customTranslationPrompt.isEmpty {
            return settings.customTranslationPrompt
        }
        return "You are a professional translator. Translate the following text to \(languageName(for: targetLang)). Preserve formatting. Return only the translated text, nothing else."
    }

    private func languageName(for code: String) -> String {
        let locale = Locale(identifier: "en")
        return locale.localizedString(forLanguageCode: code) ?? code
    }
}

/// Require the configured endpoint to answer directly; never forward credentials or text.
private final class NoProviderRedirects: NSObject, URLSessionTaskDelegate, Sendable {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}
