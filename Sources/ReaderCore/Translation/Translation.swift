import Foundation

/// One saved version of the Pinglish or English for a paragraph of a message. Earlier versions are kept.
public struct Translation: Identifiable, Hashable, Sendable {
    public enum Maker: String, Sendable {
        /// Made when the reader asked to see it.
        case first
        /// Made with Try Again.
        case retry
        /// Written during a chat with Claude, using the `farsi` tool.
        case chat
    }

    public internal(set) var id: Int64
    public var messageID: Int64
    public var kind: HelpKind
    /// The Persian it was made from. This is what ties it to a paragraph, so when a message is edited,
    /// the paragraphs that didn't change keep their translations.
    public var sourceText: String
    /// English, or Pinglish with the original punctuation.
    public var text: String
    /// Pinglish only: one reading for each Persian word, in order.
    public var readings: [Reading]?
    public var maker: Maker
    public var model: String?
    /// What the reader said was wrong.
    public var readerNote: String?
    /// What was wrong, or why the earlier version was right.
    public var explanation: String?
    public var date: Date
}
