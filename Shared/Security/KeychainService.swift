import Foundation
import Security

/// 使用 iOS Keychain 安全读写云端大模型 API Key（主 App 与 Share Extension 共享访问）
public final class KeychainService: @unchecked Sendable {
    public static let shared = KeychainService()

    private let service = "com.stigdj0916.xiaobumemory.api"
    private let accountPrefix = "provider_key_"

    private init() {}

    public func saveAPIKey(_ key: String, for preset: CloudProviderPreset) throws {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        let account = accountPrefix + preset.rawValue

        if trimmed.isEmpty {
            deleteAPIKey(for: preset)
            return
        }

        guard let data = trimmed.data(using: .utf8) else { return }

        let baseQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]

        SecItemDelete(baseQuery as CFDictionary)

        var insertQuery = baseQuery
        insertQuery[kSecValueData as String] = data
        insertQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock

        let status = SecItemAdd(insertQuery as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw KeychainError.unexpectedStatus(status)
        }
    }

    public func readAPIKey(for preset: CloudProviderPreset) -> String? {
        let account = accountPrefix + preset.rawValue
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else {
            return nil
        }
        let value = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
        return (value?.isEmpty == false) ? value : nil
    }

    public func deleteAPIKey(for preset: CloudProviderPreset) {
        let account = accountPrefix + preset.rawValue
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }

    public func hasAPIKey(for preset: CloudProviderPreset) -> Bool {
        readAPIKey(for: preset) != nil
    }
}

public enum KeychainError: LocalizedError {
    case unexpectedStatus(OSStatus)

    public var errorDescription: String? {
        switch self {
        case .unexpectedStatus(let status):
            return "Keychain 安全存储失败（状态码：\(status)）。"
        }
    }
}
