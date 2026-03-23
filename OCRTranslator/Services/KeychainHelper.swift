import Foundation
@preconcurrency import Security

/// Helper for securely storing and retrieving API keys in the Keychain
enum KeychainHelper {
    private static let accessibility = kSecAttrAccessibleWhenUnlockedThisDeviceOnly as String
    private static let dataProtectionKeychainAttribute = kSecUseDataProtectionKeychain as String
    private static let useDataProtectionKeychain = true

    enum KeychainError: Error, LocalizedError {
        case saveFailed(OSStatus)
        case retrieveFailed(OSStatus)
        case deleteFailed(OSStatus)
        case dataConversionFailed
        case itemNotFound

        var errorDescription: String? {
            switch self {
            case .saveFailed(let status):
                return "Failed to save to keychain: \(status)"
            case .retrieveFailed(let status):
                return "Failed to retrieve from keychain: \(status)"
            case .deleteFailed(let status):
                return "Failed to delete from keychain: \(status)"
            case .dataConversionFailed:
                return "Failed to convert keychain data"
            case .itemNotFound:
                return "Item not found in keychain"
            }
        }
    }

    static let googleVisionKeyService = "com.openclaw.OCRTranslator.googleVisionKey"
    static let openAIKeyService = "com.openclaw.OCRTranslator.openAIKey"

    /// Save a key to the keychain
    static func save(key: String, service: String) throws {
        guard let data = key.data(using: .utf8) else {
            throw KeychainError.dataConversionFailed
        }

        // Delete existing items in both stores before re-adding in the modern store.
        try? delete(service: service)

        let dataProtectionQuery = makeDataProtectionQuery(
            service: service,
            extraAttributes: [
                kSecValueData as String: data,
                kSecAttrAccessible as String: accessibility
            ]
        )

        let dataProtectionStatus = SecItemAdd(dataProtectionQuery as CFDictionary, nil)
        switch dataProtectionStatus {
        case errSecSuccess:
            return
        case errSecMissingEntitlement:
            let legacyQuery = makeQuery(
                service: service,
                useDataProtectionKeychain: false,
                extraAttributes: [
                    kSecValueData as String: data
                ]
            )

            let legacyStatus = SecItemAdd(legacyQuery as CFDictionary, nil)
            switch legacyStatus {
            case errSecSuccess:
                break
            case errSecDuplicateItem:
                // Item already exists — update it instead
                let updateQuery = makeQuery(service: service, useDataProtectionKeychain: false)
                let updateStatus = SecItemUpdate(
                    updateQuery as CFDictionary,
                    [kSecValueData as String: data] as CFDictionary
                )
                guard updateStatus == errSecSuccess else {
                    throw KeychainError.saveFailed(updateStatus)
                }
            default:
                throw KeychainError.saveFailed(legacyStatus)
            }
        default:
            throw KeychainError.saveFailed(dataProtectionStatus)
        }
    }

    /// Retrieve a key from the keychain
    static func retrieve(service: String) throws -> String {
        do {
            return try retrieveValue(service: service, useDataProtectionKeychain: true)
        } catch KeychainError.itemNotFound {
            let legacyKey = try retrieveValue(service: service, useDataProtectionKeychain: false)

            // Migrate legacy items opportunistically so future reads stay silent.
            try? save(key: legacyKey, service: service)
            try? deleteLegacyItem(service: service)

            return legacyKey
        }
    }

    /// Delete a key from the keychain
    static func delete(service: String) throws {
        // Try both stores independently so a failure in one doesn't prevent the other
        var lastError: KeychainError?
        do {
            try deleteItem(service: service, useDataProtectionKeychain: true)
        } catch let error as KeychainError {
            lastError = error
        }
        do {
            try deleteLegacyItem(service: service)
        } catch let error as KeychainError {
            // Only propagate if both failed for a reason other than not-found
            if let previous = lastError {
                throw previous
            }
            throw error
        }
    }

    /// Check if a key exists in the keychain (no data returned, avoids auth prompt)
    static func exists(service: String) -> Bool {
        itemExists(service: service, useDataProtectionKeychain: true)
            || itemExists(service: service, useDataProtectionKeychain: false)
    }

    private static func retrieveValue(service: String, useDataProtectionKeychain: Bool) throws -> String {
        let query = makeQuery(
            service: service,
            useDataProtectionKeychain: useDataProtectionKeychain,
            extraAttributes: [
                kSecReturnData as String: true,
                kSecMatchLimit as String: kSecMatchLimitOne
            ]
        )

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        guard status != errSecItemNotFound else {
            throw KeychainError.itemNotFound
        }

        guard status == errSecSuccess else {
            throw KeychainError.retrieveFailed(status)
        }

        guard let data = result as? Data,
              let key = String(data: data, encoding: .utf8) else {
            throw KeychainError.dataConversionFailed
        }

        return key
    }

    private static func deleteLegacyItem(service: String) throws {
        try deleteItem(service: service, useDataProtectionKeychain: false)
    }

    private static func deleteItem(service: String, useDataProtectionKeychain: Bool) throws {
        let query = makeQuery(service: service, useDataProtectionKeychain: useDataProtectionKeychain)
        let status = SecItemDelete(query as CFDictionary)

        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError.deleteFailed(status)
        }
    }

    private static func itemExists(service: String, useDataProtectionKeychain: Bool) -> Bool {
        let query = makeQuery(
            service: service,
            useDataProtectionKeychain: useDataProtectionKeychain,
            extraAttributes: [
                kSecReturnData as String: false,
                kSecMatchLimit as String: kSecMatchLimitOne
            ]
        )

        let status = SecItemCopyMatching(query as CFDictionary, nil)
        return status == errSecSuccess
    }

    private static func makeDataProtectionQuery(
        service: String,
        extraAttributes: [String: Any] = [:]
    ) -> [String: Any] {
        makeQuery(
            service: service,
            useDataProtectionKeychain: true,
            extraAttributes: extraAttributes
        )
    }

    private static func makeQuery(
        service: String,
        useDataProtectionKeychain: Bool,
        extraAttributes: [String: Any] = [:]
    ) -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service
        ]

        if useDataProtectionKeychain {
            query[dataProtectionKeychainAttribute] = useDataProtectionKeychain
        }

        for (key, value) in extraAttributes {
            query[key] = value
        }

        return query
    }
}
