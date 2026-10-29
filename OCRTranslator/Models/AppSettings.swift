import Foundation

/// Wrapper around UserDefaults for typed settings access
@MainActor
final class AppSettings {
    static let shared = AppSettings()

    private let defaults = UserDefaults.standard

    private enum Keys {
        static let hasCompletedOnboarding = "hasCompletedOnboarding"
        static let targetLanguage = "targetLanguage"
        static let autoCopyTranslation = "autoCopyTranslation"
        static let appleVisionRecognitionLevel = "appleVisionRecognitionLevel"
        static let googleVisionDetectionMode = "googleVisionDetectionMode"
        static let customTranslationPrompt = "customTranslationPrompt"
        static let useCustomTranslationPrompt = "useCustomTranslationPrompt"
        static let sourceLanguage = "sourceLanguage"
    }

    // MARK: - Onboarding

    var hasCompletedOnboarding: Bool {
        get { defaults.bool(forKey: Keys.hasCompletedOnboarding) }
        set { defaults.set(newValue, forKey: Keys.hasCompletedOnboarding) }
    }

    var translationBaseURL: String {
        get { defaults.string(forKey: "translationBaseURL") ?? "https://api.openai.com/v1" }
        set { defaults.set(newValue, forKey: "translationBaseURL") }
    }

    var translationModel: String {
        get { defaults.string(forKey: "translationModel") ?? "gpt-4o-mini" }
        set { defaults.set(newValue, forKey: "translationModel") }
    }

    // MARK: - Translation

    var targetLanguage: String {
        get { defaults.string(forKey: Keys.targetLanguage) ?? "en" }
        set { defaults.set(newValue, forKey: Keys.targetLanguage) }
    }

    var autoCopyTranslation: Bool {
        get { defaults.bool(forKey: Keys.autoCopyTranslation) }
        set { defaults.set(newValue, forKey: Keys.autoCopyTranslation) }
    }

    var customTranslationPrompt: String {
        get { defaults.string(forKey: Keys.customTranslationPrompt) ?? "" }
        set { defaults.set(newValue, forKey: Keys.customTranslationPrompt) }
    }

    var useCustomTranslationPrompt: Bool {
        get { defaults.bool(forKey: Keys.useCustomTranslationPrompt) }
        set { defaults.set(newValue, forKey: Keys.useCustomTranslationPrompt) }
    }

    // MARK: - OCR Languages

    /// Source language for OCR. "auto" means Vision auto-detects; otherwise a BCP-47 code.
    var sourceLanguage: String {
        get { defaults.string(forKey: Keys.sourceLanguage) ?? "auto" }
        set { defaults.set(newValue, forKey: Keys.sourceLanguage) }
    }

    // MARK: - OCR

    var appleVisionRecognitionLevel: String {
        get { defaults.string(forKey: Keys.appleVisionRecognitionLevel) ?? "accurate" }
        set { defaults.set(newValue, forKey: Keys.appleVisionRecognitionLevel) }
    }

    var googleVisionDetectionMode: String {
        get { defaults.string(forKey: Keys.googleVisionDetectionMode) ?? "documentTextDetection" }
        set { defaults.set(newValue, forKey: Keys.googleVisionDetectionMode) }
    }

    private init() {}
}
