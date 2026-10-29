import Foundation

// Keep checks isolated from the user's real credentials.
enum SecureKeyStore {
    static let openAIKeyService = "legacy-openai-key"
    enum StoreError: Error { case itemNotFound }
    static func retrieve(service: String) throws -> String {
        if service == openAIKeyService { return "test-key" }
        throw StoreError.itemNotFound
    }
}

final class MockProvider: URLProtocol, @unchecked Sendable {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        assert(request.httpMethod == "POST")
        assert(request.url!.path.hasSuffix("/chat/completions"))
        let stream = request.httpBodyStream!
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            if count <= 0 { break }
            data.append(contentsOf: buffer.prefix(count))
        }
        let body = try! JSONSerialization.jsonObject(with: data) as! [String: Any]
        assert(body["model"] as? String == "test-model")
        assert(body["temperature"] == nil)
        let messages = body["messages"] as! [[String: String]]
        assert(messages[1]["content"] == "hello")
        assert(messages[0]["content"] == "custom prompt")
        assert(request.value(forHTTPHeaderField: "Authorization") ==
               (request.url!.host == "api.openai.com" ? "Bearer test-key" : nil))
        let status = request.url!.host == "error.example" ? 401 : 200
        let payload = status == 401 ? #"{"error":{"message":"Invalid key"}}"# :
            (request.url!.host == "malformed.example" ? #"{"choices":[]}"# :
             #"{"choices":[{"message":{"content":" bonjour "}}]}"#)
        client!.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: status,
                                                            httpVersion: nil, headerFields: nil)!, cacheStoragePolicy: .notAllowed)
        client!.urlProtocol(self, didLoad: Data(payload.utf8))
        client!.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

@main struct TranslationCheck {
    @MainActor static func main() async throws {
        let settings = AppSettings.shared
        let oldURL = settings.translationBaseURL, oldModel = settings.translationModel
        let oldCustom = settings.useCustomTranslationPrompt, oldPrompt = settings.customTranslationPrompt
        defer {
            settings.translationBaseURL = oldURL
            settings.translationModel = oldModel
            settings.useCustomTranslationPrompt = oldCustom
            settings.customTranslationPrompt = oldPrompt
        }
        let openAI = try TranslationProvider(baseURL: "https://api.openai.com/v1/", model: " m ")
        assert(openAI.keyService == SecureKeyStore.openAIKeyService)
        assert(openAI.model == "m")
        for root in ["https://other.example/api/v1", "http://localhost:1234/v1", "http://127.0.0.1:8080/v1", "http://[::1]:8080/v1"] {
            let provider = try TranslationProvider(baseURL: root, model: "m")
            assert(provider.endpoint.absoluteString == root + "/chat/completions")
            assert(provider.keyService != openAI.keyService)
            let fullEndpoint = try TranslationProvider(baseURL: root + "/chat/completions/", model: "m")
            assert(provider.keyService == fullEndpoint.keyService)
        }
        for root in ["", "file:///tmp/key", "http://remote.example/v1", "https://user:secret@example.com", "https://example.com?key=secret", "https://example.com#fragment"] {
            do { _ = try TranslationProvider(baseURL: root, model: "m"); fatalError("Accepted invalid URL") }
            catch TranslationError.apiError { }
        }
        do { _ = try TranslationProvider(baseURL: "https://example.com", model: " "); fatalError("Accepted empty model") }
        catch TranslationError.apiError { }
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockProvider.self]
        let session = URLSession(configuration: config)
        defer { session.invalidateAndCancel() }
        let service = OpenAITranslationService(session: session)
        settings.translationModel = "test-model"
        settings.useCustomTranslationPrompt = true
        settings.customTranslationPrompt = "custom prompt"
        for root in ["https://api.openai.com/v1", "http://localhost:1234/v1"] {
            settings.translationBaseURL = root
            let result = try await service.translate("hello", from: "en", to: "fr")
            assert(result.translatedText == "bonjour")
            assert(result.sourceLanguage == "en" && result.targetLanguage == "fr")
        }
        settings.translationBaseURL = "https://error.example/v1"
        do { _ = try await service.translate("hello", from: nil, to: "fr"); fatalError("Ignored provider error") }
        catch TranslationError.apiError(let message) { assert(message == "Invalid key") }
        settings.translationBaseURL = "https://malformed.example/v1"
        do { _ = try await service.translate("hello", from: nil, to: "fr"); fatalError("Accepted malformed response") }
        catch TranslationError.translationFailed { }
        print("PASS: endpoint validation, key isolation, legacy key, optional auth, model, prompt, response and error handling")
    }
}
