import Foundation
import Synchronization
import Testing

@testable import ReaderCore

/// Gives prepared answers in turn and remembers what it was asked.
private final class PreparedTranslator: Translator {
    private let state: Mutex<(answers: [TranslationResponse], asked: [TranslationRequest])>

    init(_ answers: [ParagraphHelp]..., verdict: TranslationResponse.Verdict? = nil) {
        state = Mutex((answers.map { TranslationResponse(paragraphs: $0, model: "prepared", verdict: verdict) }, []))
    }

    var asked: [TranslationRequest] { state.withLock { $0.asked } }

    func translate(
        _ request: TranslationRequest, onParagraph: @escaping @Sendable (ParagraphHelp) -> Void
    ) async throws -> TranslationResponse {
        let answer = state.withLock { state in
            state.asked.append(request)
            return state.answers.isEmpty
                ? TranslationResponse(paragraphs: [], model: "prepared") : state.answers.removeFirst()
        }
        answer.paragraphs.forEach(onParagraph)
        return answer
    }
}

struct TranslationDeskTests {
    private let library: Library

    init() throws { library = try Library() }

    private func desk(_ translator: PreparedTranslator) -> TranslationDesk {
        TranslationDesk(store: library.store, translator: translator)
    }

    @Test func `saves a translation of the Persian paragraphs`() async throws {
        let message = try library.add("سلام\nhello\nخوبی؟", number: 1, author: nil)
        let translator = PreparedTranslator([.init(id: 0, text: "Hi"), .init(id: 2, text: "You OK?")])
        let made = try await desk(translator).translate(message, into: .english)
        #expect(made.paragraphs.map(\.text) == ["Hi", "You OK?"])
        #expect(try library.store.currentTranslation(of: message, kind: .english)?.id == made.id)
        #expect(translator.asked.map { $0.paragraphs.map(\.id) } == [[0, 2]])
    }

    @Test func `asks once more for a missing paragraph`() async throws {
        let message = try library.add("سلام\nخوبی؟", number: 1)
        let translator = PreparedTranslator([.init(id: 0, text: "Hi")], [.init(id: 1, text: "You OK?")])
        let made = try await desk(translator).translate(message, into: .english)
        #expect(made.paragraphs.map(\.text) == ["Hi", "You OK?"])
        #expect(translator.asked.last?.paragraphs.map(\.id) == [1])
    }

    @Test func `saves nothing if part never comes`() async throws {
        let message = try library.add("سلام\nخوبی؟", number: 1)
        let translator = PreparedTranslator([.init(id: 0, text: "Hi")])
        await #expect(throws: TranslationDesk.Problem.incomplete) {
            try await desk(translator).translate(message, into: .english)
        }
        #expect(try library.store.versions(of: message, kind: .english).isEmpty)
    }

    @Test func `sends a group's nearby messages without names`() async throws {
        try library.add("کی میاد؟", number: 1, author: 5)
        try library.add("من @realname هستم", number: 2, author: 6)
        let message = try library.add("باشه @realname", number: 3, author: 5, replyTo: 2)
        try library.add("مرسی", number: 4, author: 8)
        let translator = PreparedTranslator([.init(id: 0, text: "OK @user1")])
        let made = try await desk(translator).translate(message, into: .english)

        let asked = try #require(translator.asked.first)
        #expect(asked.before.map(\.speaker) == ["A", "B"])
        #expect(asked.speaker == "A")
        #expect(asked.after.map(\.speaker) == ["C"])
        #expect(asked.replyingTo?.speaker == "B")
        let sent = String(decoding: try ClaudePrompt.material(for: asked), as: UTF8.self)
        #expect(!sent.contains("realname"))
        #expect(!sent.contains("Name "))
        #expect(made.paragraphs.first?.text == "OK @realname")
    }

    @Test func `sends a channel post by itself`() async throws {
        try library.add("خبر اول", number: 1, author: nil)
        let message = try library.add("خبر دوم", number: 2, author: nil)
        let translator = PreparedTranslator([.init(id: 0, text: "Second story")])
        _ = try await desk(translator).translate(message, into: .english)
        #expect(translator.asked.first?.before.isEmpty == true)
        #expect(translator.asked.first?.speaker == nil)
    }

    @Test func `a correction is saved with its lesson, which is used next time`() async throws {
        let message = try library.add("رو چی ریپ زدی", number: 1)
        let wrong = try library.store.addTranslation(
            for: message, kind: .english, paragraphs: [.init(id: 0, text: "What did you rip?")], maker: .first)
        let verdict = TranslationResponse.Verdict(
            changed: true, explanation: "It means reply.", lessons: [.init(word: "ریپ", note: "reply")])
        let translator = PreparedTranslator([.init(id: 0, text: "What did you reply to?")], verdict: verdict)
        let made = try await desk(translator).retry(wrong, of: message, readerNote: "Isn't it reply?")
        #expect(made.maker == .retry)
        #expect(made.explanation == "It means reply.")
        #expect(translator.asked.first?.retry?.readerNote == "Isn't it reply?")

        let next = try library.add("ریپ بزن", number: 2)
        let second = PreparedTranslator([.init(id: 0, text: "Reply")])
        _ = try await desk(second).translate(next, into: .english)
        #expect(second.asked.first?.wordNotes.map(\.note) == ["reply"])
    }

    @Test func `an answer that holds up stays word for word and teaches nothing`() async throws {
        let message = try library.add("سلام", number: 1)
        let right = try library.store.addTranslation(
            for: message, kind: .english, paragraphs: [.init(id: 0, text: "Hi")], maker: .first)
        let verdict = TranslationResponse.Verdict(
            changed: false, explanation: "It was right.", lessons: [.init(word: "سلام", note: "hi")])
        let translator = PreparedTranslator([.init(id: 0, text: "Hi there")], verdict: verdict)
        let made = try await desk(translator).retry(right, of: message, readerNote: nil)
        #expect(made.paragraphs == right.paragraphs)
        #expect(try library.store.wordNotes().isEmpty)
    }

    @Test func `rehearsing saves nothing and leaves out word notes`() async throws {
        let message = try library.add("ریپ", number: 1)
        try library.store.remember(word: "ریپ", note: "reply")
        let translator = PreparedTranslator([.init(id: 0, text: "Rip")])
        _ = try await desk(translator).rehearse(message, into: .english)
        #expect(translator.asked.first?.wordNotes.isEmpty == true)
        #expect(try library.store.versions(of: message, kind: .english).isEmpty)
    }
}
