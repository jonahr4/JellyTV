import Foundation
import Security

/// Keeps the session and device ID in the Keychain, on this Apple TV only.
struct SessionStore: Sendable {
    struct KeychainError: Error, Equatable {
        let status: OSStatus
    }

    private enum Key: String {
        case session, deviceID
    }

    /// Tests use their own service name so they never touch a real session.
    var service = "com.jonahrothman.jellytv"

    /// Nil when nobody is signed in, or when an older format can't be read.
    func session() throws -> Session? {
        try read(.session).flatMap { try? JSONDecoder().decode(Session.self, from: $0) }
    }

    func save(_ session: Session) throws {
        try write(JSONEncoder().encode(session), to: .session)
    }

    /// Signing out keeps the device ID, so Jellyfin sees the same Apple TV next time.
    func deleteSession() throws {
        let status = SecItemDelete(query(.session) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError(status: status)
        }
    }

    /// Created the first time it's needed, then never changes.
    func deviceID() throws -> String {
        if let data = try read(.deviceID) { return String(decoding: data, as: UTF8.self) }
        let id = UUID().uuidString
        try write(Data(id.utf8), to: .deviceID)
        return id
    }

    private func read(_ key: Key) throws -> Data? {
        var query = query(key)
        query[kSecReturnData] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        switch status {
        case errSecSuccess: return result as? Data
        case errSecItemNotFound: return nil
        default: throw KeychainError(status: status)
        }
    }

    private func write(_ data: Data, to key: Key) throws {
        let values: [CFString: Any] = [
            kSecValueData: data,
            // Never synced or restored to another device.
            kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        var status = SecItemUpdate(query(key) as CFDictionary, values as CFDictionary)
        if status == errSecItemNotFound {
            let item = query(key).merging(values) { _, new in new }
            status = SecItemAdd(item as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw KeychainError(status: status) }
    }

    private func query(_ key: Key) -> [CFString: Any] {
        [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: key.rawValue,
        ]
    }
}
