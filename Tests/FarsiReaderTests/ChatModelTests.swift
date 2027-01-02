import Foundation
import Testing

@testable import FarsiReader
@testable import ReaderCore

/// A group on Telegram, with numbered messages and every fifth from a bot.
@MainActor private final class NumberedSource: MessageSource {
    struct Offline: Error {}

    var newest: Int64
    var isOffline = false

    init(newest: Int64) { self.newest = newest }

    func message(_ number: Int64, in chat: Chat) -> IncomingMessage {
        IncomingMessage(
            chatID: chat.id, number: number, date: Date(timeIntervalSince1970: Double(number)), authorID: 7,
            authorName: "Name", isBot: number % 5 == 0, text: "پیام \(number)")
    }

    func messages(in chat: Chat, before number: Int64?, count: Int) async throws -> MessagePage {
        if isOffline { throw Offline() }
        let last = min(newest, (number ?? .max) - 1)
        let first = max(1, last - Int64(count) + 1)
        guard first <= last else { return MessagePage(messages: [], lowestNumber: nil, reachesStart: true) }
        return MessagePage(
            messages: (first...last).map { message($0, in: chat) }, lowestNumber: first, reachesStart: first == 1)
    }

    func newerMessages(in chat: Chat, after number: Int64, count: Int) async throws -> NewerPage {
        if isOffline { throw Offline() }
        let last = min(newest, number + Int64(count))
        guard number < last else { return NewerPage(messages: [], highestNumber: nil, reachesNewest: true) }
        return NewerPage(
            messages: (number + 1...last).map { message($0, in: chat) }, highestNumber: last,
            reachesNewest: last == newest)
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

    private func open(_ source: NumberedSource, showsBots: Bool = true) async -> ChatModel {
        let desk = TranslationDesk(store: store, translator: NoTranslator())
        let chat = ChatModel(chat: group, store: store, source: source, desk: desk, showsBots: showsBots)
        await chat.refresh()
        return chat
    }

    /// Messages arriving while the app is open, as `AppModel` takes them in.
    private func arrive(_ numbers: ClosedRange<Int64>, from source: NumberedSource, in chat: ChatModel) throws {
        for number in numbers {
            source.newest = max(source.newest, number)
            try store.save([source.message(number, in: group)])
            try chat.reload()
        }
    }

    private func numbers(_ chat: ChatModel) -> [Int64] { chat.messages.map(\.message.content.number) }

    private func savedCount() throws -> Int { try store.messages(chatID: group.id, limit: 10_000).count }

    @Test func `left at the newest message, follows new ones without piling up`() async throws {
        let source = NumberedSource(newest: 300)
        let chat = await open(source)
        #expect(numbers(chat) == Array(261...300))
        for first in stride(from: Int64(301), to: 1300, by: 100) {
            try arrive(first...first + 99, from: source, in: chat)
            #expect(chat.messages.count <= chat.limit)
            #expect(numbers(chat).last == first + 99)
        }
        #expect(!chat.hasNewer)
        #expect(try savedCount() == 1040)
    }

    @Test func `left partway up, stays put while new messages wait below`() async throws {
        let source = NumberedSource(newest: 300)
        let chat = await open(source)
        await chat.loadOlder()
        #expect(!chat.readerIs(atBottom: false))
        let before = numbers(chat)
        try arrive(301...1300, from: source, in: chat)
        #expect(numbers(chat) == before)
        #expect(chat.hasNewer)
        #expect(try savedCount() == 1080)
    }

    @Test func `scrolling up and back down shows every message in order, a few pages at a time`() async throws {
        let source = NumberedSource(newest: 500)
        let chat = await open(source)
        chat.readerIs(atBottom: false)
        var seen = Set(numbers(chat))
        func check() {
            let now = numbers(chat)
            #expect(now.count <= chat.limit)
            #expect(now == Array(now[0]...now[now.count - 1]))
            seen.formUnion(now)
        }
        while !chat.reachesStart { await chat.loadOlder(); check() }
        #expect(numbers(chat).first == 1)
        #expect(seen.count == 500)
        seen = Set(numbers(chat))
        while chat.hasNewer { await chat.loadNewer(); check() }
        #expect(numbers(chat).last == 500)
        #expect(seen.count == 500)
        #expect(!chat.reachesStart)
        #expect(chat.readerIs(atBottom: true))
        #expect(try savedCount() == 500)
    }

    @Test func `fills in what Telegram left out while the Mac was asleep`() async throws {
        let source = NumberedSource(newest: 300)
        let chat = await open(source)
        chat.readerIs(atBottom: false)
        // Only the last of each batch is passed on.
        for number: Int64 in [450, 600, 700] { try arrive(number...number, from: source, in: chat) }
        #expect(numbers(chat).last == 300)
        while chat.hasNewer {
            await chat.loadNewer()
            let now = numbers(chat)
            #expect(now == Array(now[0]...now[now.count - 1]))
        }
        #expect(numbers(chat).last == 700)
        #expect(try savedCount() == 440)
    }

    @Test func `fills gaps above the newest messages too`() async throws {
        let source = NumberedSource(newest: 300)
        let chat = await open(source)
        for number: Int64 in [450, 600] { try arrive(number...number, from: source, in: chat) }
        await chat.refresh()
        #expect(numbers(chat) == Array(561...600))
        chat.readerIs(atBottom: false)
        for _ in 0..<8 { await chat.loadOlder() }
        #expect(numbers(chat) == Array(241...360))
    }

    @Test func `coming back to the app doesn't move a reader who is further up`() async throws {
        let source = NumberedSource(newest: 300)
        let chat = await open(source)
        await chat.loadOlder()
        chat.readerIs(atBottom: false)
        source.newest = 1000
        await chat.refresh()
        #expect(numbers(chat) == Array(221...300))
        #expect(chat.hasNewer)
        await chat.goToNewest()
        #expect(numbers(chat) == Array(961...1000))
        #expect(!chat.hasNewer)
        #expect(chat.readerIs(atBottom: true))
    }

    @Test func `saved messages can be read both ways offline`() async throws {
        let source = NumberedSource(newest: 400)
        let chat = await open(source)
        chat.readerIs(atBottom: false)
        while !chat.reachesStart { await chat.loadOlder() }
        source.isOffline = true
        while chat.hasNewer { await chat.loadNewer() }
        #expect(numbers(chat) == Array(281...400))
        #expect(chat.problem != nil)
        while chat.hasOlderSaved { await chat.loadOlder() }
        #expect(numbers(chat) == Array(1...120))
        source.isOffline = false
        await chat.refresh()
        #expect(chat.problem == nil)
    }

    @Test func `counts only the messages in sight when bots are hidden`() async throws {
        let source = NumberedSource(newest: 600)
        let chat = await open(source, showsBots: false)
        chat.readerIs(atBottom: false)
        for _ in 0..<6 { await chat.loadOlder() }
        #expect(chat.messages.count { !$0.message.content.isBot } == chat.limit)
        #expect(chat.messages.count > chat.limit)
    }

    @Test func `help left open on a message is still open when it comes back`() async throws {
        let source = NumberedSource(newest: 400)
        let chat = await open(source)
        let message = try #require(chat.messages.first { $0.message.content.number == 390 })
        message.paragraphs[0][.english].isShown = true
        chat.readerIs(atBottom: false)
        for _ in 0..<4 { await chat.loadOlder() }
        #expect(!chat.messages.contains { $0.id == message.id })
        while chat.hasNewer { await chat.loadNewer() }
        let returned = try #require(chat.messages.first { $0.id == message.id })
        #expect(returned.paragraphs[0][.english].isShown)
        #expect(chat.messages.count { $0.hasHelp } == 1)
    }

    @Test func `an empty chat shows its first message`() async throws {
        let source = NumberedSource(newest: 0)
        let chat = await open(source)
        #expect(chat.messages.isEmpty)
        try arrive(1...1, from: source, in: chat)
        #expect(numbers(chat) == [1])
    }
}
