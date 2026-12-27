import Foundation

/// A message as it arrives from a source such as Telegram.
public struct IncomingMessage: Hashable, Sendable {
    public var chatID: Int64
    /// The message's number in its chat. Later messages have higher numbers.
    public var number: Int64
    public var date: Date
    public var authorID: Int64?
    public var authorName: String?
    public var isBot: Bool
    public var replyTo: Int64?
    public var text: String
    /// What came with the text, such as "Photo".
    public var attachment: String?

    public init(
        chatID: Int64, number: Int64, date: Date, authorID: Int64? = nil, authorName: String? = nil,
        isBot: Bool = false, replyTo: Int64? = nil, text: String, attachment: String? = nil
    ) {
        self.chatID = chatID
        self.number = number
        self.date = date
        self.authorID = authorID
        self.authorName = authorName
        self.isBot = isBot
        self.replyTo = replyTo
        self.text = text
        self.attachment = attachment
    }
}

/// A saved message. `id` is a short number that also works with the `farsi` tool.
public struct Message: Identifiable, Hashable, Sendable {
    public let id: Int64
    public var content: IncomingMessage

    public var text: String { content.text }
    public var paragraphs: [Paragraph] { Paragraph.split(content.text) }
    public var hasPersian: Bool { PersianText.hasPersian(content.text) }
}
