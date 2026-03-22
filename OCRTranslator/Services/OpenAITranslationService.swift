import Foundation

/// Translation service using OpenAI's chat completions API
final class OpenAITranslationService: TranslationService, Sendable {
    private let baseURL = "https://api.openai.com/v1/chat/completions"
    private let model = "gpt-4o-mini"

    func translate(_ text: String, from sourceLang: String?, to targetLang: String) async throws -> TranslationResult {
        // Retrieve API key from Keychain
        let apiKey: String
        do {
            apiKey = try KeychainHelper.retrieve(service: KeychainHelper.openAIKeyService)
        } catch KeychainHelper.KeychainError.itemNotFound {
            throw TranslationError.missingAPIKey
        } catch {
            throw TranslationError.missingAPIKey
        }

        // Build system prompt (needs MainActor for AppSettings access)
        let systemPrompt = await buildSystemPrompt(targetLang: targetLang)

        // Create request body
        let requestBody: [String: Any] = [
            "model": model,
            "messages": [
                ["role": "system", "content": systemPrompt],
                ["role": "user", "content": text]
            ],
            "temperature": 0.3
        ]

        guard let url = URL(string: baseURL) else {
            throw TranslationError.networkError("Invalid URL")
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw TranslationError.translationFailed
        }

        guard httpResponse.statusCode == 200 else {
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
            provider: "OpenAI",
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
