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

    private func current(_ message: Message, _ paragraph: Int = 0) throws -> Translation? {
        try library.store.currentTranslation(of: message.paragraphs[paragraph], in: message, kind: .english)
    }

    @Test func `translates one paragraph, sending the rest of the message to explain it`() async throws {
        let message = try library.add("سلام\nخوبی؟", number: 1, author: nil)
        let translator = PreparedTranslator([.init(id: 1, text: "You OK?")])
        try await desk(translator).translate([message.paragraphs[1]], of: message, into: .english)
        #expect(try current(message, 1)?.text == "You OK?")
        #expect(try current(message, 0) == nil)
        let asked = try #require(translator.asked.first)
        #expect(asked.paragraphs.map(\.id) == [1])
        #expect(asked.wholeMessage == "سلام\nخوبی؟")
    }

    @Test func `translates a whole message, leaving out what isn't Persian`() async throws {
        let message = try library.add("سلام\nhello\nخوبی؟", number: 1, author: nil)
        let translator = PreparedTranslator([.init(id: 0, text: "Hi"), .init(id: 2, text: "You OK?")])
        let made = try await desk(translator).translate(message.paragraphs, of: message, into: .english)
        #expect(made.map(\.text) == ["Hi", "You OK?"])
        #expect(translator.asked.map { $0.paragraphs.map(\.id) } == [[0, 2]])
    }

    @Test func `doesn't send a one-paragraph message twice over`() async throws {
        let message = try library.add("سلام", number: 1)
        let translator = PreparedTranslator([.init(id: 0, text: "Hi")])
        try await desk(translator).translate(message.paragraphs, of: message, into: .english)
        #expect(translator.asked.first?.wholeMessage == nil)
    }

    @Test func `asks once more for a missing paragraph`() async throws {
        let message = try library.add("سلام\nخوبی؟", number: 1)
        let translator = PreparedTranslator([.init(id: 0, text: "Hi")], [.init(id: 1, text: "You OK?")])
        let made = try await desk(translator).translate(message.paragraphs, of: message, into: .english)
        #expect(made.map(\.text) == ["Hi", "You OK?"])
        #expect(translator.asked.last?.paragraphs.map(\.id) == [1])
    }

    @Test func `keeps what arrived and says so if the rest never comes`() async throws {
        let message = try library.add("سلام\nخوبی؟", number: 1)
        let translator = PreparedTranslator([.init(id: 0, text: "Hi")])
        await #expect(throws: TranslationDesk.Problem.incomplete) {
            try await desk(translator).translate(message.paragraphs, of: message, into: .english)
        }
        #expect(try current(message, 0)?.text == "Hi")
        #expect(try current(message, 1) == nil)
    }

    @Test func `sends a group's nearby messages without names`() async throws {
        try library.add("کی میاد؟", number: 1, author: 5)
        try library.add("من @realname هستم", number: 2, author: 6)
        let message = try library.add("باشه @realname\nمرسی @realname", number: 3, author: 5, replyTo: 2)
        try library.add("مرسی", number: 4, author: 8)
        let translator = PreparedTranslator([.init(id: 0, text: "OK @user1")])
        let made = try await desk(translator).translate([message.paragraphs[0]], of: message, into: .english)

        let asked = try #require(translator.asked.first)
        #expect(asked.before.map(\.speaker) == ["A", "B"])
        #expect(asked.speaker == "A")
        #expect(asked.after.map(\.speaker) == ["C"])
        #expect(asked.replyingTo?.speaker == "B")
        let sent = String(decoding: try ClaudePrompt.material(for: asked), as: UTF8.self)
        #expect(sent.contains("whole_message"))
        #expect(!sent.contains("realname"))
        #expect(!sent.contains("Name "))
        #expect(made.first?.text == "OK @realname")
    }

    @Test func `sends a channel post by itself`() async throws {
        try library.add("خبر اول", number: 1, author: nil)
        let message = try library.add("خبر دوم", number: 2, author: nil)
        let translator = PreparedTranslator([.init(id: 0, text: "Second story")])
        try await desk(translator).translate(message.paragraphs, of: message, into: .english)
        #expect(translator.asked.first?.before.isEmpty == true)
        #expect(translator.asked.first?.speaker == nil)
    }

    @Test func `a correction is saved with its lesson, which is used next time`() async throws {
        let message = try library.add("رو چی ریپ زدی", number: 1)
        let wrong = try library.store.addTranslation(
            for: message.paragraphs[0], in: message, kind: .english, text: "What did you rip?", maker: .first)
        let verdict = TranslationResponse.Verdict(
            changed: true, explanation: "It means reply.", lessons: [.init(word: "ریپ", note: "reply")])
        let translator = PreparedTranslator([.init(id: 0, text: "What did you reply to?")], verdict: verdict)
        let made = try await desk(translator).retry(
            wrong, of: message.paragraphs[0], in: message, readerNote: "Isn't it reply?")
        #expect(made.maker == .retry)
        #expect(made.explanation == "It means reply.")
        #expect(translator.asked.first?.retry?.readerNote == "Isn't it reply?")
        #expect(translator.asked.first?.retry?.earlier.map(\.text) == ["What did you rip?"])

        let next = try library.add("ریپ بزن\nباشه", number: 2)
        let second = PreparedTranslator([.init(id: 0, text: "Reply")], [.init(id: 1, text: "OK")])
        try await desk(second).translate([next.paragraphs[0]], of: next, into: .english)
        try await desk(second).translate([next.paragraphs[1]], of: next, into: .english)
        #expect(second.asked.map { $0.wordNotes.map(\.note) } == [["reply"], []])
    }

    @Test func `an answer that holds up stays word for word and teaches nothing`() async throws {
        let message = try library.add("سلام", number: 1)
        let right = try library.store.addTranslation(
            for: message.paragraphs[0], in: message, kind: .english, text: "Hi", maker: .first)
        let verdict = TranslationResponse.Verdict(
            changed: false, explanation: "It was right.", lessons: [.init(word: "سلام", note: "hi")])
        let translator = PreparedTranslator([.init(id: 0, text: "Hi there")], verdict: verdict)
        let made = try await desk(translator).retry(right, of: message.paragraphs[0], in: message, readerNote: nil)
        #expect(made.text == right.text)
        #expect(try library.store.wordNotes().isEmpty)
    }

    @Test func `rehearsing saves nothing and leaves out word notes`() async throws {
        let message = try library.add("ریپ", number: 1)
        try library.store.remember(word: "ریپ", note: "reply")
        let translator = PreparedTranslator([.init(id: 0, text: "Rip")])
        let fresh = try await desk(translator).rehearse(message.paragraphs[0], of: message, into: .english)
        #expect(fresh?.text == "Rip")
        #expect(translator.asked.first?.wordNotes.isEmpty == true)
        #expect(try current(message) == nil)
    }
}
