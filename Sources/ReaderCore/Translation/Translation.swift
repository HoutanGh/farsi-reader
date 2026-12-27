import Foundation

/// One saved version of the Pinglish or English for a message. Earlier versions are kept.
public struct Translation: Identifiable, Hashable, Sendable {
    public enum Maker: String, Sendable {
        /// Made when the reader asked to see it.
        case first
        /// Made with Try Again.
        case retry
        /// Written during a chat with Claude, using the `farsi` tool.
        case chat
    }

    public let id: Int64
    public var messageID: Int64
    public var kind: HelpKind
    /// The message's text at the time. If the message has since been edited, this version is out of date.
    public var sourceText: String
    public var paragraphs: [ParagraphHelp]
    public var maker: Maker
    public var model: String?
    /// What the reader said was wrong.
    public var readerNote: String?
    /// What was wrong, or why the earlier version was right.
    public var explanation: String?
    public var date: Date
}
