import Foundation
import Testing

@testable import ReaderCore

struct ReaderStoreTests {
    private let library: Library
    private var store: ReaderStore { library.store }

    init() throws { library = try Library() }

    // MARK: Messages

    @Test func `pages through messages in order`() throws {
        for number in 1...10 { try library.add("پیام \(number)", number: Int64(number)) }
        let newest = try store.messages(chatID: library.group, limit: 3)
        #expect(newest.map(\.content.number) == [8, 9, 10])
        #expect(try store.messages(chatID: library.group, before: 8, limit: 2).map(\.content.number) == [6, 7])
        #expect(try store.messages(chatID: library.group, after: 8, limit: 5).map(\.content.number) == [9, 10])
        #expect(try store.messages(chatID: library.group, from: 9).map(\.content.number) == [9, 10])
    }

    @Test func `saving a message twice keeps its number and takes the new text`() throws {
        let first = try library.add("سلام", number: 1)
        let second = try library.add("سلام!", number: 1)
        #expect(first.id == second.id)
        #expect(second.text == "سلام!")
    }

    @Test func `ignores messages from chats that aren't followed`() throws {
        try store.save([IncomingMessage(chatID: -99, number: 1, date: .now, text: "سلام")])
        #expect(try store.messages(chatID: -99, limit: 5).isEmpty)
    }

    @Test func `unfollowing a chat removes everything saved from it`() throws {
        let message = try library.add("سلام", number: 1)
        try store.addTranslation(for: message.paragraphs[0], in: message, kind: .english, text: "Hi", maker: .retry)
        try store.unfollow(library.group)
        #expect(try store.message(message.id) == nil)
        #expect(try store.corrections().isEmpty)
        #expect(try store.chats().map(\.id) == [library.channel])
    }

    @Test func `following again updates the title and keeps the link`() throws {
        let link = ChatLink(text: "@somewhere", wantsComments: true)
        try store.follow(Chat(id: library.group, title: "Group", kind: .group, link: link))
        try store.follow(Chat(id: library.group, title: "New name", kind: .group))
        let chat = try #require(try store.chats().first)
        #expect(chat.title == "New name")
        #expect(chat.link == link)
    }

    // MARK: Translations

    @Test func `keeps every version of a paragraph and can go back`() throws {
        let message = try library.add("سلام\nخوبی؟", number: 1)
        let (hello, howAreYou) = (message.paragraphs[0], message.paragraphs[1])
        let first = try store.addTranslation(for: hello, in: message, kind: .english, text: "Hi", maker: .first)
        try store.addTranslation(for: howAreYou, in: message, kind: .english, text: "You OK?", maker: .first)
        try store.addTranslation(
            for: hello, in: message, kind: .english, text: "Hello", maker: .chat, explanation: "Politer")
        #expect(try store.currentTranslation(of: hello, in: message, kind: .english)?.text == "Hello")
        #expect(try store.currentTranslation(of: howAreYou, in: message, kind: .english)?.text == "You OK?")
        #expect(try store.versions(of: hello, in: message, kind: .english).map(\.text) == ["Hi", "Hello"])
        #expect(try store.corrections().map(\.explanation) == ["Politer"])

        try store.use(first)
        #expect(try store.currentTranslation(of: hello, in: message, kind: .english)?.id == first.id)
        #expect(try store.currentTranslation(of: howAreYou, in: message, kind: .english)?.text == "You OK?")
        #expect(try store.corrections().isEmpty)
        #expect(try store.currentTranslation(of: hello, in: message, kind: .pinglish) == nil)
    }

    @Test func `an edit only loses the translations of paragraphs that changed`() throws {
        let message = try library.add("سلام\nخوبی؟", number: 1)
        for paragraph in message.paragraphs {
            try store.addTranslation(for: paragraph, in: message, kind: .english, text: "Hi", maker: .first)
        }
        try store.updateText(chatID: library.group, number: 1, text: "تازه\nسلام\nخوبین؟", attachment: nil)
        let edited = try #require(try store.message(message.id))
        let kept = try edited.paragraphs.map { try store.currentTranslation(of: $0, in: edited, kind: .english)?.text }
        #expect(kept == [nil, "Hi", nil])
    }

    @Test func `splits translations saved for whole messages by the first version`() throws {
        let file = library.folder.appending(path: "older.sqlite")
        let older = try Database(at: file)
        try older.script(
            """
            CREATE TABLE chats (id INTEGER PRIMARY KEY, title TEXT NOT NULL, kind TEXT NOT NULL, position INTEGER NOT NULL,
                link TEXT, comments INTEGER NOT NULL DEFAULT 0);
            CREATE TABLE messages (id INTEGER PRIMARY KEY AUTOINCREMENT,
                chat INTEGER NOT NULL REFERENCES chats(id) ON DELETE CASCADE, number INTEGER NOT NULL, date REAL NOT NULL,
                author INTEGER, author_name TEXT, is_bot INTEGER NOT NULL, reply_to INTEGER, text TEXT NOT NULL,
                attachment TEXT, UNIQUE (chat, number));
            CREATE TABLE translations (id INTEGER PRIMARY KEY AUTOINCREMENT,
                message INTEGER NOT NULL REFERENCES messages(id) ON DELETE CASCADE, kind TEXT NOT NULL,
                source_text TEXT NOT NULL, paragraphs TEXT NOT NULL, maker TEXT NOT NULL, model TEXT, reader_note TEXT,
                explanation TEXT, date REAL NOT NULL, is_current INTEGER NOT NULL);
            CREATE INDEX translations_by_message ON translations (message, kind);
            INSERT INTO chats VALUES (-1, 'Group', 'group', 1, NULL, 0);
            INSERT INTO messages VALUES (5, -1, 1, 0, 7, 'A', 0, NULL, 'سلام\nok\nخوبی؟', NULL);
            INSERT INTO translations VALUES (1, 5, 'english', 'سلام\nok\nخوبی؟',
                '[{"id":0,"text":"Hi"},{"id":2,"text":"Good?"}]', 'first', 'm', NULL, NULL, 10, 0);
            INSERT INTO translations VALUES (2, 5, 'english', 'سلام\nok\nخوبی؟',
                '[{"id":0,"text":"Hi"},{"id":2,"text":"You OK?"}]', 'chat', NULL, NULL, 'Clearer', 20, 1);
            INSERT INTO translations VALUES (3, 5, 'pinglish', 'سلام\nok\nخوبی؟',
                '[{"id":0,"text":"salâm","readings":[{"text":"salâm","isUnsure":true}]}]', 'first', 'm', NULL, NULL, 30, 1);
            """)
        // Opening it twice makes sure the change is only made once.
        _ = try ReaderStore(at: file)
        let store = try ReaderStore(at: file)
        let message = try #require(try store.message(5))
        let last = message.paragraphs[2]
        #expect(try store.versions(of: last, in: message, kind: .english).map(\.text) == ["Good?", "You OK?"])
        let current = try store.currentTranslation(of: last, in: message, kind: .english)
        #expect(current?.text == "You OK?")
        #expect(current?.maker == .chat)
        #expect(current?.explanation == "Clearer")
        #expect(current?.date == Date(timeIntervalSince1970: 20))
        let pinglish = try store.currentTranslation(of: message.paragraphs[0], in: message, kind: .pinglish)
        #expect(pinglish?.readings == [Reading(text: "salâm", isUnsure: true)])
    }

    // MARK: Word notes

    @Test func `finds notes about whole words, however they're typed`() throws {
        try store.remember(word: "ریپ", note: "reply")
        try store.remember(word: "دمت گرم", note: "nice one")
        #expect(try store.wordNotes(for: "رو چی ريپ زدی؟").map(\.note) == ["reply"])
        #expect(try store.wordNotes(for: "دمت، گرم!").map(\.note) == ["nice one"])
        #expect(try store.wordNotes(for: "تریپ دمت").isEmpty)
    }

    @Test func `a new note replaces the old one, and can be forgotten`() throws {
        try store.remember(word: "كتاب", note: "old")
        try store.remember(word: " کتاب ", note: "new")
        #expect(try store.wordNotes().map(\.note) == ["new"])
        try store.forget(word: "کتاب")
        #expect(try store.wordNotes().isEmpty)
    }

    // MARK: Between the app and the tool

    @Test func `notices changes made by the tool, but not its own`() throws {
        let tool = try library.openAgain()
        let before = try store.outsideChangeCount()
        try store.remember(word: "یک", note: "one")
        #expect(try store.outsideChangeCount() == before)
        try tool.remember(word: "دو", note: "two")
        #expect(try store.outsideChangeCount() != before)
        #expect(try store.wordNotes().count == 2)
    }

    @Test func `passes on chat requests and the open paragraph`() throws {
        let tool = try library.openAgain()
        let link = ChatLink(text: "@somewhere", wantsComments: true)
        try tool.requestChat(link)
        let request = try #require(try store.chatRequests().first)
        #expect(request.link == link)
        try store.setProblem("Not found", for: request)
        #expect(try tool.chatRequests().first?.problem == "Not found")
        try store.removeRequest(request)
        #expect(try tool.chatRequests().isEmpty)

        #expect(try tool.openPlace() == nil)
        try store.setOpenPlace(messageID: 42, paragraph: 3)
        let place = try #require(try tool.openPlace())
        #expect(place == (messageID: 42, paragraph: 3))
    }
}
