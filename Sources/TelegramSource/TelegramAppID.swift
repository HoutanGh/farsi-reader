import Foundation

/// The free ID each person gets for their own copy of the app at my.telegram.org.
public struct TelegramAppID: Codable, Sendable {
    public var id: Int
    public var hash: String

    /// Nil unless both look right, to catch a slip before Telegram does.
    public init?(id: String, hash: String) {
        let hash = hash.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard let id = Int(id.trimmingCharacters(in: .whitespacesAndNewlines)), id > 0,
            hash.wholeMatch(of: /[0-9a-f]{32}/) != nil
        else { return nil }
        self.id = id
        self.hash = hash
    }
}
