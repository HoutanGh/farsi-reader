import Foundation
import ReaderCore
import Security

/// Keeps the app ID and the key to Telegram's files in the Mac's keychain.
enum Keychain {
    enum Item: String {
        case appID = "Telegram app ID"
        case databaseKey = "Telegram files key"
    }

    /// Test copies, which keep their files elsewhere, use a file there and never touch the keychain.
    /// macOS asks the reader before a rebuilt app can open what an earlier build saved.
    private static func testFile(_ item: Item) -> URL? {
        guard ProcessInfo.processInfo.environment["FARSI_READER_HOME"] != nil else { return nil }
        return AppFolder.url.appending(path: "\(item.rawValue).test")
    }

    private static func query(_ item: Item) -> [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: "Farsi Reader", kSecAttrAccount: item.rawValue]
    }

    static func read(_ item: Item) throws -> Data? {
        if let file = testFile(item) { return try? Data(contentsOf: file) }
        var request = query(item)
        request[kSecReturnData] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(request as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        try check(status)
        return result as? Data
    }

    static func save(_ data: Data, as item: Item) throws {
        if let file = testFile(item) { return try data.write(to: file) }
        let status = SecItemUpdate(query(item) as CFDictionary, [kSecValueData: data] as CFDictionary)
        if status == errSecItemNotFound {
            var request = query(item)
            request[kSecValueData] = data
            try check(SecItemAdd(request as CFDictionary, nil))
        } else {
            try check(status)
        }
    }

    static func remove(_ item: Item) {
        if let file = testFile(item) {
            try? FileManager.default.removeItem(at: file)
            return
        }
        SecItemDelete(query(item) as CFDictionary)
    }

    /// The key to Telegram's files, made the first time it's needed.
    static func databaseKey() throws -> Data {
        if let key = try read(.databaseKey) { return key }
        var bytes = [UInt8](repeating: 0, count: 32)
        try check(SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes))
        let key = Data(bytes)
        try save(key, as: .databaseKey)
        return key
    }

    private static func check(_ status: OSStatus) throws {
        guard status != errSecSuccess else { return }
        let reason = SecCopyErrorMessageString(status, nil) as String? ?? "error \(status)"
        throw TelegramProblem.other("The keychain couldn't be used: \(reason)")
    }
}
