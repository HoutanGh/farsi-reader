import Foundation
import Synchronization

/// The saved chats, messages, translations and corrections.
public final class ReaderStore: Sendable {
    private let database: Mutex<Database>

    public init(at url: URL = AppFolder.library) throws {
        try AppFolder.create(url.deletingLastPathComponent())
        let opened = try Database(at: url)
        try opened.script(Self.schema)
        database = Mutex(opened)
    }

    private static let schema = """
        CREATE TABLE IF NOT EXISTS chats (
            id INTEGER PRIMARY KEY, title TEXT NOT NULL, kind TEXT NOT NULL, position INTEGER NOT NULL,
            link TEXT, comments INTEGER NOT NULL DEFAULT 0);
        CREATE TABLE IF NOT EXISTS messages (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            chat INTEGER NOT NULL REFERENCES chats(id) ON DELETE CASCADE,
            number INTEGER NOT NULL, date REAL NOT NULL, author INTEGER, author_name TEXT,
            is_bot INTEGER NOT NULL, reply_to INTEGER, text TEXT NOT NULL, attachment TEXT,
            UNIQUE (chat, number));
        CREATE TABLE IF NOT EXISTS translations (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            message INTEGER NOT NULL REFERENCES messages(id) ON DELETE CASCADE,
            kind TEXT NOT NULL, source_text TEXT NOT NULL, paragraphs TEXT NOT NULL, maker TEXT NOT NULL,
            model TEXT, reader_note TEXT, explanation TEXT, date REAL NOT NULL, is_current INTEGER NOT NULL);
        CREATE INDEX IF NOT EXISTS translations_by_message ON translations (message, kind);
        CREATE TABLE IF NOT EXISTS word_notes (
            id INTEGER PRIMARY KEY AUTOINCREMENT, key TEXT NOT NULL UNIQUE, word TEXT NOT NULL, note TEXT NOT NULL);
        CREATE TABLE IF NOT EXISTS chat_requests (
            id INTEGER PRIMARY KEY AUTOINCREMENT, link TEXT NOT NULL, comments INTEGER NOT NULL, problem TEXT);
        CREATE TABLE IF NOT EXISTS state (key TEXT PRIMARY KEY, value TEXT NOT NULL);
        """

    /// Changes whenever another program, such as the `farsi` tool, saves something.
    public func outsideChangeCount() throws -> Int64 {
        try database.withLock { try $0.query("PRAGMA data_version") { $0.integer(0) }.first ?? 0 }
    }
}

// MARK: - Chats

extension ReaderStore {
    public func chats() throws -> [Chat] {
        try database.withLock {
            try $0.query("SELECT id, title, kind, link, comments FROM chats ORDER BY position, title") { row in
                Chat(
                    id: row.integer(0), title: row.text(1), kind: Chat.Kind(rawValue: row.text(2)) ?? .group,
                    link: row.optionalText(3).map { ChatLink(text: $0, wantsComments: row.integer(4) != 0) })
            }
        }
    }

    /// Follows a chat, or updates its title if it's already followed.
    public func follow(_ chat: Chat) throws {
        try database.withLock {
            _ = try $0.run(
                """
                INSERT INTO chats (id, title, kind, link, comments, position)
                VALUES (?, ?, ?, ?, ?, (SELECT COALESCE(MAX(position), 0) + 1 FROM chats))
                ON CONFLICT (id) DO UPDATE SET title = excluded.title, kind = excluded.kind,
                    link = COALESCE(excluded.link, link),
                    comments = CASE WHEN excluded.link IS NULL THEN comments ELSE excluded.comments END
                """,
                [
                    .integer(chat.id), .text(chat.title), .text(chat.kind.rawValue), .optional(chat.link?.text),
                    .integer(chat.link?.wantsComments == true ? 1 : 0),
                ])
        }
    }

    /// Stops following a chat and removes its saved messages and translations.
    public func unfollow(_ chatID: Int64) throws {
        try database.withLock { _ = try $0.run("DELETE FROM chats WHERE id = ?", [.integer(chatID)]) }
    }
}

// MARK: - Messages

extension ReaderStore {
    /// Saves messages, updating any whose text has changed. Messages from other chats are ignored.
    public func save(_ messages: [IncomingMessage]) throws {
        guard !messages.isEmpty else { return }
        try database.withLock { database in
            try database.transaction {
                for message in messages {
                    try database.run(
                        """
                        INSERT INTO messages
                            (chat, number, date, author, author_name, is_bot, reply_to, text, attachment)
                        SELECT ?, ?, ?, ?, ?, ?, ?, ?, ? WHERE EXISTS (SELECT 1 FROM chats WHERE id = ?)
                        ON CONFLICT (chat, number) DO UPDATE SET
                            text = excluded.text, attachment = excluded.attachment,
                            author_name = COALESCE(excluded.author_name, author_name)
                        """,
                        [
                            .integer(message.chatID), .integer(message.number), .real(message.date.timeIntervalSince1970),
                            .optional(message.authorID), .optional(message.authorName), .integer(message.isBot ? 1 : 0),
                            .optional(message.replyTo), .text(message.text), .optional(message.attachment),
                            .integer(message.chatID),
                        ])
                }
            }
        }
    }

    public func updateText(chatID: Int64, number: Int64, text: String, attachment: String?) throws {
        try database.withLock {
            _ = try $0.run(
                "UPDATE messages SET text = ?, attachment = ? WHERE chat = ? AND number = ?",
                [.text(text), .optional(attachment), .integer(chatID), .integer(number)])
        }
    }

    public func delete(chatID: Int64, numbers: [Int64]) throws {
        try database.withLock { database in
            try database.transaction {
                for number in numbers {
                    try database.run(
                        "DELETE FROM messages WHERE chat = ? AND number = ?", [.integer(chatID), .integer(number)])
                }
            }
        }
    }

    private static let messageColumns =
        "id, chat, number, date, author, author_name, is_bot, reply_to, text, attachment"

    private static func message(_ row: Database.Row) -> Message {
        Message(
            id: row.integer(0),
            content: IncomingMessage(
                chatID: row.integer(1), number: row.integer(2), date: Date(timeIntervalSince1970: row.real(3)),
                authorID: row.optionalInteger(4), authorName: row.optionalText(5), isBot: row.integer(6) != 0,
                replyTo: row.optionalInteger(7), text: row.text(8), attachment: row.optionalText(9)))
    }

    private func messages(_ rest: String, _ values: [Database.Value]) throws -> [Message] {
        try database.withLock {
            try $0.query("SELECT \(Self.messageColumns) FROM messages \(rest)", values, Self.message)
        }
    }

    public func message(_ id: Int64) throws -> Message? {
        try messages("WHERE id = ?", [.integer(id)]).first
    }

    public func message(chatID: Int64, number: Int64) throws -> Message? {
        try messages("WHERE chat = ? AND number = ?", [.integer(chatID), .integer(number)]).first
    }

    /// Every saved message from `number` on, oldest first.
    public func messages(chatID: Int64, from number: Int64) throws -> [Message] {
        try messages("WHERE chat = ? AND number >= ? ORDER BY number", [.integer(chatID), .integer(number)])
    }

    /// The last `limit` messages before `number`, or the newest ones, oldest first.
    public func messages(chatID: Int64, before number: Int64? = nil, limit: Int) throws -> [Message] {
        try messages(
            "WHERE chat = ? AND number < ? ORDER BY number DESC LIMIT ?",
            [.integer(chatID), .integer(number ?? .max), .integer(Int64(limit))]
        ).reversed()
    }

    /// The next `limit` messages after `number`, oldest first.
    public func messages(chatID: Int64, after number: Int64, limit: Int) throws -> [Message] {
        try messages(
            "WHERE chat = ? AND number > ? ORDER BY number LIMIT ?",
            [.integer(chatID), .integer(number), .integer(Int64(limit))])
    }

    /// Messages containing `text`, newest first.
    public func search(_ text: String, limit: Int) throws -> [Message] {
        try messages("WHERE instr(text, ?) > 0 ORDER BY date DESC LIMIT ?", [.text(text), .integer(Int64(limit))])
    }
}

// MARK: - Translations

extension ReaderStore {
    private static let translationColumns =
        "id, message, kind, source_text, paragraphs, maker, model, reader_note, explanation, date"

    private static func translation(_ row: Database.Row) throws -> Translation {
        Translation(
            id: row.integer(0), messageID: row.integer(1), kind: HelpKind(rawValue: row.text(2)) ?? .english,
            sourceText: row.text(3),
            paragraphs: try JSONDecoder().decode([ParagraphHelp].self, from: Data(row.text(4).utf8)),
            maker: Translation.Maker(rawValue: row.text(5)) ?? .first, model: row.optionalText(6),
            readerNote: row.optionalText(7), explanation: row.optionalText(8),
            date: Date(timeIntervalSince1970: row.real(9)))
    }

    private func translations(_ rest: String, _ values: [Database.Value]) throws -> [Translation] {
        try database.withLock {
            try $0.query("SELECT \(Self.translationColumns) FROM translations \(rest)", values, Self.translation)
        }
    }

    /// The version being shown, unless the message has been edited since.
    public func currentTranslation(of message: Message, kind: HelpKind) throws -> Translation? {
        try translations(
            "WHERE message = ? AND kind = ? AND is_current = 1 AND source_text = ?",
            [.integer(message.id), .text(kind.rawValue), .text(message.text)]
        ).first
    }

    /// Every version made for the message as it now reads, oldest first.
    public func versions(of message: Message, kind: HelpKind) throws -> [Translation] {
        try translations(
            "WHERE message = ? AND kind = ? AND source_text = ? ORDER BY id",
            [.integer(message.id), .text(kind.rawValue), .text(message.text)])
    }

    /// The version now in use for everything that has been corrected.
    public func corrections() throws -> [Translation] {
        try translations("WHERE is_current = 1 AND maker != 'first' ORDER BY id", [])
    }

    /// Saves a new version and shows it in place of the earlier one, which is kept.
    @discardableResult
    public func addTranslation(
        for message: Message, kind: HelpKind, paragraphs: [ParagraphHelp], maker: Translation.Maker,
        model: String? = nil, readerNote: String? = nil, explanation: String? = nil
    ) throws -> Translation {
        let json = String(decoding: try JSONEncoder().encode(paragraphs), as: UTF8.self)
        let date = Date.now
        let id = try database.withLock { database in
            try database.transaction {
                try database.run(
                    "UPDATE translations SET is_current = 0 WHERE message = ? AND kind = ?",
                    [.integer(message.id), .text(kind.rawValue)])
                try database.run(
                    """
                    INSERT INTO translations (message, kind, source_text, paragraphs, maker, model,
                        reader_note, explanation, date, is_current) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 1)
                    """,
                    [
                        .integer(message.id), .text(kind.rawValue), .text(message.text), .text(json),
                        .text(maker.rawValue), .optional(model), .optional(readerNote), .optional(explanation),
                        .real(date.timeIntervalSince1970),
                    ])
                return database.lastInsertedID
            }
        }
        return Translation(
            id: id, messageID: message.id, kind: kind, sourceText: message.text, paragraphs: paragraphs, maker: maker,
            model: model, readerNote: readerNote, explanation: explanation, date: date)
    }

    /// Goes back, or forward, to another saved version.
    public func use(_ translation: Translation) throws {
        try database.withLock {
            _ = try $0.run(
                "UPDATE translations SET is_current = (id = ?) WHERE message = ? AND kind = ?",
                [.integer(translation.id), .integer(translation.messageID), .text(translation.kind.rawValue)])
        }
    }
}

// MARK: - Word notes

extension ReaderStore {
    public func wordNotes() throws -> [WordNote] {
        try database.withLock {
            try $0.query("SELECT id, word, note FROM word_notes ORDER BY id") { row in
                WordNote(id: row.integer(0), word: row.text(1), note: row.text(2))
            }
        }
    }

    /// The notes about words that appear in `text`.
    public func wordNotes(for text: String) throws -> [WordNote] {
        // Spaces at both ends, so that notes match whole words and phrases only.
        let words = PersianText.words(in: text).map { PersianText.normalised(text[$0]) }
        let line = " \(words.joined(separator: " ")) "
        return try wordNotes().filter { line.contains(" \(Self.key(for: $0.word)) ") }
    }

    /// Remembers a note, replacing any earlier one about the same word.
    public func remember(word: String, note: String) throws {
        let word = word.trimmingCharacters(in: .whitespacesAndNewlines)
        let key = Self.key(for: word)
        guard !key.isEmpty else { return }
        try database.withLock {
            _ = try $0.run(
                """
                INSERT INTO word_notes (key, word, note) VALUES (?, ?, ?)
                ON CONFLICT (key) DO UPDATE SET word = excluded.word, note = excluded.note
                """, [.text(key), .text(word), .text(note)])
        }
    }

    public func forget(word: String) throws {
        try database.withLock {
            _ = try $0.run("DELETE FROM word_notes WHERE key = ?", [.text(Self.key(for: word))])
        }
    }

    private static func key(for word: String) -> String {
        PersianText.words(in: word).map { PersianText.normalised(word[$0]) }.joined(separator: " ")
    }
}

// MARK: - Between the app and the `farsi` tool

extension ReaderStore {
    /// The message the reader last used in the app.
    public func openMessageID() throws -> Int64? {
        try database.withLock {
            try $0.query("SELECT value FROM state WHERE key = 'open_message'") { Int64($0.text(0)) }.first ?? nil
        }
    }

    public func setOpenMessage(_ id: Int64) throws {
        try database.withLock {
            _ = try $0.run("INSERT OR REPLACE INTO state (key, value) VALUES ('open_message', ?)", [.text(String(id))])
        }
    }

    /// Chats that have been asked for but not found yet. Only the app can look them up in Telegram.
    public func chatRequests() throws -> [ChatRequest] {
        try database.withLock {
            try $0.query("SELECT id, link, comments, problem FROM chat_requests ORDER BY id") { row in
                ChatRequest(
                    id: row.integer(0), link: ChatLink(text: row.text(1), wantsComments: row.integer(2) != 0),
                    problem: row.optionalText(3))
            }
        }
    }

    public func requestChat(_ link: ChatLink) throws {
        try database.withLock {
            _ = try $0.run(
                "INSERT INTO chat_requests (link, comments) VALUES (?, ?)",
                [.text(link.text), .integer(link.wantsComments ? 1 : 0)])
        }
    }

    public func setProblem(_ problem: String, for request: ChatRequest) throws {
        try database.withLock {
            _ = try $0.run("UPDATE chat_requests SET problem = ? WHERE id = ?", [.text(problem), .integer(request.id)])
        }
    }

    public func removeRequest(_ request: ChatRequest) throws {
        try database.withLock { _ = try $0.run("DELETE FROM chat_requests WHERE id = ?", [.integer(request.id)]) }
    }
}
