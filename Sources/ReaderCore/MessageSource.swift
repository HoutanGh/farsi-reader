import Foundation

/// Somewhere messages come from. Adding another source leaves reading and translation unchanged.
public protocol MessageSource: Sendable {
    /// The newest messages, or those before `number`, in any order. Asks for about `count` of them.
    func messages(in chat: Chat, before number: Int64?, count: Int) async throws -> MessagePage
}

/// Some of a chat's history.
public struct MessagePage: Sendable {
    public var messages: [IncomingMessage]
    /// The lowest number looked at, which may be a message that wasn't worth showing.
    public var lowestNumber: Int64?
    /// Whether the chat has nothing older.
    public var reachesStart: Bool

    public init(messages: [IncomingMessage], lowestNumber: Int64?, reachesStart: Bool) {
        self.messages = messages
        self.lowestNumber = lowestNumber
        self.reachesStart = reachesStart
    }
}

/// Something that happened in a chat while the app was open.
public enum ChatEvent: Sendable {
    case new(IncomingMessage)
    case edited(chatID: Int64, number: Int64, text: String, attachment: String?)
    case deleted(chatID: Int64, numbers: [Int64])
}
