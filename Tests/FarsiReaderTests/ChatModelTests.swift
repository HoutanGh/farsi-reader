import Foundation
import Testing

@testable import FarsiReader
@testable import ReaderCore

/// A chat of numbered messages that remembers how often it was asked for some.
@MainActor private final class NumberedSource: MessageSource {
    struct Offline: Error {}

    var newest: Int64
    var isOffline = false
    private(set) var timesAsked = 0

    init(newest: Int64) { self.newest = newest }

    func message(_ number: Int64, in chat: Chat) -> IncomingMessage {
        IncomingMessage(
            chatID: chat.id, number: number, date: Date(timeIntervalSince1970: Double(number)), authorID: 7,
            authorName: "Name", isBot: number % 5 == 0, text: "پیام \(number)")
    }

    func messages(in chat: Chat, before number: Int64?, count: Int) async throws -> MessagePage {
        timesAsked += 1
        if isOffline { throw Offline() }
        let last = min(newest, (number ?? .max) - 1)
        let first = max(1, last - Int64(count) + 1)
        guard first <= last else { return MessagePage(messages: [], lowestNumber: nil, reachesStart: true) }
        return MessagePage(
            messages: (first...last).map { message($0, in: chat) }, lowestNumber: first, reachesStart: first == 1)
    }
}

private struct NoTranslator: Translator {
    func translate(
        _ request: TranslationRequest, onParagraph: @escaping @Sendable (ParagraphHelp) -> Void
    ) async throws -> TranslationResponse {
        TranslationResponse(paragraphs: [], model: "none")
    }
}

final class ChatModelTests {
    private let folder = URL.temporaryDirectory.appending(path: "farsi-tests-\(UUID().uuidString)")
    private let store: ReaderStore
    private let group = Chat(id: -1, title: "Group", kind: .group)

    init() throws {
        store = try ReaderStore(at: folder.appending(path: "library.sqlite"))
        try store.follow(group)
    }

    deinit { try? FileManager.default.removeItem(at: folder) }

    /// A chat that has been opened and scrolled back until this many messages are loaded.
    private func open(_ source: NumberedSource, scrolledTo count: Int) async -> ChatModel {
        let chat = ChatModel(
            chat: group, store: store, source: source, desk: TranslationDesk(store: store, translator: NoTranslator()))
        await chat.refresh()
        while chat.messages.count < count { await chat.loadOlder(showingBots: true) }
        return chat
    }

    private func numbers(_ chat: ChatModel) -> [Int64] { chat.messages.map(\.message.content.number) }

    private func savedCount() throws -> Int { try store.messages(chatID: group.id, limit: 10_000).count }

    @Test func `lets go of all but the newest page, and deletes nothing`() async throws {
        let chat = await open(NumberedSource(newest: 300), scrolledTo: 160)
        #expect(try savedCount() == 160)
        try chat.letGoOfOlder(showingBots: true)
        #expect(numbers(chat) == Array(261...300))
        #expect(chat.hasLetGo)
        #expect(try savedCount() == 160)
    }

    @Test func `keeps everything until there are more than three pages`() async throws {
        let chat = await open(NumberedSource(newest: 300), scrolledTo: 120)
        try chat.letGoOfOlder(showingBots: true)
        #expect(chat.messages.count == 120)
        #expect(!chat.hasLetGo)
    }

    @Test func `counts only the messages on screen when bots are hidden`() async throws {
        let chat = await open(NumberedSource(newest: 300), scrolledTo: 160)
        try chat.letGoOfOlder(showingBots: false)
        #expect(chat.messages.count { !$0.message.content.isBot } == 40)
        #expect(chat.messages.last?.message.content.number == 300)
    }

    @Test func `messages let go come back in order without asking Telegram, even offline`() async throws {
        let source = NumberedSource(newest: 300)
        let chat = await open(source, scrolledTo: 160)
        try chat.letGoOfOlder(showingBots: true)
        source.isOffline = true
        let asked = source.timesAsked
        for _ in 0..<3 { await chat.loadOlder(showingBots: true) }
        #expect(numbers(chat) == Array(141...300))
        #expect(source.timesAsked == asked)
        #expect(!chat.hasLetGo)

        source.isOffline = false
        await chat.loadOlder(showingBots: true)
        #expect(numbers(chat) == Array(101...300))
        #expect(source.timesAsked == asked + 1)
    }

    @Test func `still knows where the chat begins`() async throws {
        let source = NumberedSource(newest: 150)
        let chat = await open(source, scrolledTo: 150)
        #expect(chat.reachesStart)
        try chat.letGoOfOlder(showingBots: true)
        #expect(!chat.reachesStart)
        let asked = source.timesAsked
        while !chat.reachesStart { await chat.loadOlder(showingBots: true) }
        #expect(numbers(chat) == Array(1...150))
        #expect(source.timesAsked == asked)
    }

    @Test func `help left open on a message is still open when it comes back`() async throws {
        let chat = await open(NumberedSource(newest: 300), scrolledTo: 160)
        let message = try #require(chat.messages.first { $0.message.content.number == 250 })
        message.paragraphs[0][.english].isShown = true
        try chat.letGoOfOlder(showingBots: true)
        #expect(!chat.messages.contains { $0.id == message.id })
        await chat.loadOlder(showingBots: true)
        let returned = try #require(chat.messages.first { $0.id == message.id })
        #expect(returned.paragraphs[0][.english].isShown)
        #expect(chat.messages.count { $0.hasHelp } == 1)
    }

    @Test func `new messages arrive as before, and add up again`() async throws {
        let source = NumberedSource(newest: 300)
        let chat = await open(source, scrolledTo: 160)
        try chat.letGoOfOlder(showingBots: true)
        try store.save((301...390).map { source.message($0, in: group) })
        try chat.reload()
        #expect(numbers(chat) == Array(261...390))
        try chat.letGoOfOlder(showingBots: true)
        #expect(numbers(chat) == Array(351...390))
        source.newest = 390
        await chat.refresh()
        #expect(numbers(chat) == Array(351...390))
        while chat.hasLetGo { await chat.loadOlder(showingBots: true) }
        #expect(numbers(chat) == Array(141...390))
    }

    @Test func `after a long time away, loads back from the newest messages`() async throws {
        let source = NumberedSource(newest: 100)
        let chat = await open(source, scrolledTo: 100)
        #expect(chat.reachesStart)
        source.newest = 1000
        await chat.refresh()
        #expect(numbers(chat) == Array(801...1000))
        #expect(!chat.reachesStart)
        await chat.loadOlder(showingBots: true)
        #expect(numbers(chat) == Array(761...1000))
    }
}
