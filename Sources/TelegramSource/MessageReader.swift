import Foundation
import ReaderCore
import TDLibKit

/// Turns Telegram's messages into the app's own.
enum MessageReader {
    struct Content {
        var text: String
        var attachment: String?
    }

    /// Nil for things that aren't messages, such as someone joining.
    static func message(_ message: TDLibKit.Message) -> IncomingMessage? {
        guard let content = content(message.content) else { return nil }
        // Only one picture in an album carries the words. The rest would be empty.
        if content.text.isEmpty, message.mediaAlbumId.rawValue != 0 { return nil }
        var author: Int64?
        if !message.isChannelPost {
            author = switch message.senderId {
            case .messageSenderUser(let sender): sender.userId
            case .messageSenderChat(let sender): sender.chatId
            }
        }
        var replyTo: Int64?
        if case .messageReplyToMessage(let reply) = message.replyTo, reply.chatId == message.chatId {
            replyTo = reply.messageId
        }
        return IncomingMessage(
            chatID: message.chatId, number: message.id, date: Date(timeIntervalSince1970: Double(message.date)),
            authorID: author, replyTo: replyTo, text: content.text, attachment: content.attachment)
    }

    static func content(_ content: MessageContent) -> Content? {
        switch content {
        case .messageText(let message): Content(text: message.text.text)
        case .messageRichMessage(let message): Content(text: plainText(of: message.message))
        case .messagePhoto(let message): Content(text: message.caption.text, attachment: "Photo")
        case .messageVideo(let message): Content(text: message.caption.text, attachment: "Video")
        case .messageAnimation(let message): Content(text: message.caption.text, attachment: "GIF")
        case .messageDocument(let message): Content(text: message.caption.text, attachment: "File")
        case .messageAudio(let message): Content(text: message.caption.text, attachment: "Audio")
        case .messageVoiceNote(let message): Content(text: message.caption.text, attachment: "Voice message")
        case .messageVideoNote: Content(text: "", attachment: "Video message")
        case .messageSticker(let message): Content(text: "", attachment: "Sticker \(message.sticker.emoji)")
        case .messageAnimatedEmoji(let message): Content(text: message.emoji)
        case .messagePoll(let message):
            Content(
                text: ([message.poll.question.text] + message.poll.options.map(\.text.text)).joined(separator: "\n"),
                attachment: "Poll")
        default: nil
        }
    }

    /// Whether this is a long formatted post that Telegram has only sent the start of.
    static func isCutShort(_ content: MessageContent) -> Bool {
        if case .messageRichMessage(let message) = content { !message.message.isFull } else { false }
    }

    /// The words of a post with headings, lists and so on, one block to a line.
    static func plainText(of message: RichMessage) -> String {
        guard let data = try? JSONEncoder().encode(message.blocks),
            let blocks = try? JSONSerialization.jsonObject(with: data) as? [Any]
        else { return "" }
        return blocks.flatMap(lines).joined(separator: "\n")
    }

    /// Blocks can hold other blocks, and text can hold other text, so this follows both down.
    private static func lines(in value: Any) -> [String] {
        if let list = value as? [Any] { return list.flatMap(lines) }
        guard let object = value as? [String: Any] else { return [] }
        if let type = object["@type"] as? String, type.hasPrefix("richText") {
            let words = words(in: object)
            return words.isEmpty ? [] : [words]
        }
        // Dictionaries have no order, so the main words come first and the rest by name.
        let keys = object.keys.sorted { ($0 == "text" ? "" : $0) < ($1 == "text" ? "" : $1) }
        return keys.flatMap { lines(in: object[$0] as Any) }
    }

    private static func words(in value: Any) -> String {
        if let list = value as? [Any] { return list.map(words).joined() }
        guard let object = value as? [String: Any] else { return "" }
        if object["@type"] as? String == "richTextPlain" { return object["text"] as? String ?? "" }
        return words(in: object["texts"] ?? object["text"] ?? "")
    }
}
