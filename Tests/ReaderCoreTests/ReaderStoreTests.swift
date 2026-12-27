import Foundation
import Testing

@testable import ReaderCore

struct ReaderStoreTests {
    private let library: Library
    private var store: ReaderStore { library.store }

    init() throws { library = try Library() }

    private func english(_ text: String) -> [ParagraphHelp] { [ParagraphHelp(id: 0, text: text)] }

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
        try store.addTranslation(for: message, kind: .english, paragraphs: english("Hi"), maker: .retry)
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

    @Test func `keeps every version and can go back`() throws {
        let message = try library.add("سلام", number: 1)
        let first = try store.addTranslation(for: message, kind: .english, paragraphs: english("Hi"), maker: .first)
        try store.addTranslation(
            for: message, kind: .english, paragraphs: english("Hello"), maker: .chat, explanation: "Politer")
        #expect(try store.currentTranslation(of: message, kind: .english)?.paragraphs == english("Hello"))
        #expect(try store.versions(of: message, kind: .english).count == 2)
        #expect(try store.corrections().map(\.explanation) == ["Politer"])

        try store.use(first)
        #expect(try store.currentTranslation(of: message, kind: .english)?.id == first.id)
        #expect(try store.corrections().isEmpty)
        #expect(try store.currentTranslation(of: message, kind: .pinglish) == nil)
    }

    @Test func `an edited message needs a new translation`() throws {
        let message = try library.add("سلام", number: 1)
        try store.addTranslation(for: message, kind: .english, paragraphs: english("Hi"), maker: .first)
        try store.updateText(chatID: library.group, number: 1, text: "خداحافظ", attachment: nil)
        let edited = try #require(try store.message(message.id))
        #expect(try store.currentTranslation(of: edited, kind: .english) == nil)
        #expect(try store.versions(of: edited, kind: .english).isEmpty)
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

    @Test func `passes on chat requests and the open message`() throws {
        let tool = try library.openAgain()
        let link = ChatLink(text: "@somewhere", wantsComments: true)
        try tool.requestChat(link)
        let request = try #require(try store.chatRequests().first)
        #expect(request.link == link)
        try store.setProblem("Not found", for: request)
        #expect(try tool.chatRequests().first?.problem == "Not found")
        try store.removeRequest(request)
        #expect(try tool.chatRequests().isEmpty)

        #expect(try tool.openMessageID() == nil)
        try store.setOpenMessage(42)
        #expect(try tool.openMessageID() == 42)
    }
}
