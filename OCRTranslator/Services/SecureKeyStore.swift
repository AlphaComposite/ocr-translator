import Foundation
import CryptoKit
import IOKit

/// Encrypted file-based API key storage that persists across app rebuilds.
///
/// Keys are encrypted with AES-GCM using a key derived from the machine's
/// hardware UUID, so they are tied to the device but not to the app's
/// code signing identity.
enum SecureKeyStore {

    static let googleVisionKeyService = KeychainHelper.googleVisionKeyService
    static let openAIKeyService = KeychainHelper.openAIKeyService

    enum StoreError: Error, LocalizedError {
        case encryptionFailed
        case decryptionFailed
        case dataConversionFailed
        case itemNotFound

        var errorDescription: String? {
            switch self {
            case .encryptionFailed:  return "Failed to encrypt key"
            case .decryptionFailed:  return "Failed to decrypt key"
            case .dataConversionFailed: return "Failed to convert key data"
            case .itemNotFound:      return "Key not found"
            }
        }
    }

    // MARK: - Public API

    static func save(key: String, service: String) throws {
        guard let plaintext = key.data(using: .utf8) else {
            throw StoreError.dataConversionFailed
        }

        let sealed = try AES.GCM.seal(plaintext, using: deriveKey())
        guard let combined = sealed.combined else {
            throw StoreError.encryptionFailed
        }

        let url = urlForService(service)
        try ensureDirectory()
        try combined.write(to: url, options: .atomic)

        // Restrict to owner-only read/write
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o600],
            ofItemAtPath: url.path
        )
    }

    static func retrieve(service: String) throws -> String {
        let url = urlForService(service)

        guard FileManager.default.fileExists(atPath: url.path) else {
            throw StoreError.itemNotFound
        }

        let combined = try Data(contentsOf: url)
        let box = try AES.GCM.SealedBox(combined: combined)
        let plaintext = try AES.GCM.open(box, using: deriveKey())

        guard let key = String(data: plaintext, encoding: .utf8) else {
            throw StoreError.dataConversionFailed
        }

        return key
    }

    static func delete(service: String) throws {
        let url = urlForService(service)
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        try FileManager.default.removeItem(at: url)
    }

    static func exists(service: String) -> Bool {
        FileManager.default.fileExists(atPath: urlForService(service).path)
    }

    // MARK: - Migration

    /// Attempt to read keys from the legacy keychain and migrate them to the
    /// encrypted file store. Silently skips if nothing to migrate.
    static func migrateFromKeychainIfNeeded() {
        for service in [openAIKeyService, googleVisionKeyService] {
            guard !exists(service: service) else { continue }
            guard let key = try? KeychainHelper.retrieve(service: service) else { continue }
            try? save(key: key, service: service)
            try? KeychainHelper.delete(service: service)
        }
    }

    // MARK: - Internals

    private static let storeDirectory: URL = {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport.appendingPathComponent("OCRTranslator", isDirectory: true)
    }()

    private static func urlForService(_ service: String) -> URL {
        let filename = service.replacingOccurrences(of: ".", with: "_") + ".enc"
        return storeDirectory.appendingPathComponent(filename)
    }

    private static func ensureDirectory() throws {
        try FileManager.default.createDirectory(
            at: storeDirectory,
            withIntermediateDirectories: true
        )
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o700],
            ofItemAtPath: storeDirectory.path
        )
    }

    /// Derive a stable 256-bit encryption key from the machine's hardware UUID.
    private static func deriveKey() -> SymmetricKey {
        let uuid = hardwareUUID()
        let keyMaterial = Data(uuid.utf8)
        let derived = SHA256.hash(data: keyMaterial)
        return SymmetricKey(data: derived)
    }

    /// Read the hardware UUID from IOKit. Falls back to a stable per-user
    /// identifier if IOKit is unavailable.
    private static func hardwareUUID() -> String {
        let service = IOServiceGetMatchingService(
            kIOMasterPortDefault,
            IOServiceMatching("IOPlatformExpertDevice")
        )
        defer { IOObjectRelease(service) }

        if let uuidRef = IORegistryEntryCreateCFProperty(
            service,
            "IOPlatformUUID" as CFString,
            kCFAllocatorDefault,
            0
        )?.takeRetainedValue() as? String {
            return uuidRef
        }

        return NSUserName() + ProcessInfo.processInfo.hostName
    }
}
