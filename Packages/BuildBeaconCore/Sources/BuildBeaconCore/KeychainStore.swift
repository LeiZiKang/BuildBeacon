import Foundation
import Security

/// Storage abstraction for App Store Connect API credentials so tests can inject an in-memory store.
public protocol ASCCredentialStoring: Sendable {
    func load() -> ASCCredentials?
    @discardableResult
    func save(_ credentials: ASCCredentials) -> Bool
    func clear()
    func removeCredentials() -> Bool
}

extension ASCCredentialStoring {
    public func removeCredentials() -> Bool {
        clear()
        return load() == nil
    }
}

/// Stores App Store Connect API credentials securely in the local macOS Keychain.
/// Private keys never touch UserDefaults, plain files, or any remote server.
public struct KeychainCredentialStore: ASCCredentialStoring, Sendable {
    public let service: String
    public let account: String

    public init(
        service: String = "io.github.leizikang.buildbeacon.credentials",
        account: String = "appstoreconnect-api"
    ) {
        self.service = service
        self.account = account
    }

    public func load() -> ASCCredentials? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else { return nil }
        return try? JSONDecoder().decode(ASCCredentials.self, from: data)
    }

    @discardableResult
    public func save(_ credentials: ASCCredentials) -> Bool {
        guard let data = try? JSONEncoder().encode(credentials) else { return false }
        let baseQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let attributes = [kSecValueData as String: data]
        let status = SecItemUpdate(baseQuery as CFDictionary, attributes as CFDictionary)
        guard status == errSecItemNotFound else { return status == errSecSuccess }

        var addQuery = baseQuery
        addQuery[kSecValueData as String] = data
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        return SecItemAdd(addQuery as CFDictionary, nil) == errSecSuccess
    }

    public func clear() {
        _ = removeCredentials()
    }

    public func removeCredentials() -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let status = SecItemDelete(query as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }
}
