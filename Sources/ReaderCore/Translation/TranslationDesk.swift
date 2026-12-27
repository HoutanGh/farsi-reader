import Foundation

/// Gets help for paragraphs of a message: gathers what the translator needs, checks the answer and saves it.
public struct TranslationDesk: Sendable {
    enum Problem: LocalizedError {
        case incomplete
        var errorDescription: String? { "Part of the translation didn't come back. Try again." }
    }

    private let store: ReaderStore
    private let translator: any Translator

    public init(store: ReaderStore, translator: any Translator) {
        self.store = store
        self.translator = translator
    }

    /// Translates paragraphs of a message for the first time and saves the results. Whatever arrives
    /// is kept, even if the rest doesn't.
    @discardableResult
    public func translate(
        _ paragraphs: [Paragraph], of message: Message, into kind: HelpKind,
        onParagraph: @escaping @Sendable (ParagraphHelp) -> Void = { _ in }
    ) async throws -> [Translation] {
        let paragraphs = paragraphs.filter(\.hasPersian)
        let answer = try await answer(for: paragraphs, of: message, kind: kind, onParagraph: onParagraph)
        let made = try paragraphs.compactMap { paragraph in
            try answer.help[paragraph.id].map {
                try store.addTranslation(
                    for: paragraph, in: message, kind: kind, text: $0.text, readings: $0.readings, maker: .first,
                    model: answer.model)
            }
        }
        guard made.count == paragraphs.count else { throw Problem.incomplete }
        return made
    }

    /// Looks again at a translation the reader doubts. The answer is saved even if nothing changed,
    /// so the explanation stays with it.
    @discardableResult
    public func retry(
        _ translation: Translation, of paragraph: Paragraph, in message: Message, readerNote: String?
    ) async throws -> Translation {
        let earlier = ParagraphHelp(id: paragraph.id, text: translation.text, readings: translation.readings)
        let answer = try await answer(
            for: [paragraph], of: message, kind: translation.kind,
            retry: .init(earlier: [earlier], readerNote: readerNote))
        guard let fresh = answer.help[paragraph.id] else { throw Problem.incomplete }
        let changed = answer.verdict?.changed ?? true
        if changed {
            for lesson in answer.verdict?.lessons ?? [] {
                try store.remember(word: lesson.word, note: lesson.note)
            }
        }
        let help = changed ? fresh : earlier
        return try store.addTranslation(
            for: paragraph, in: message, kind: translation.kind, text: help.text, readings: help.readings,
            maker: .retry, model: answer.model, readerNote: readerNote, explanation: answer.verdict?.explanation)
    }

    /// Translates without saving or using word notes, to see whether a model or prompt still gets
    /// a corrected paragraph right by itself.
    public func rehearse(_ paragraph: Paragraph, of message: Message, into kind: HelpKind) async throws -> ParagraphHelp? {
        try await answer(for: [paragraph], of: message, kind: kind, usesWordNotes: false).help[paragraph.id]
    }

    private struct Answer {
        var help: [Paragraph.ID: ParagraphHelp]
        var model: String
        var verdict: TranslationResponse.Verdict?
    }

    private func answer(
        for paragraphs: [Paragraph], of message: Message, kind: HelpKind, retry: TranslationRequest.Retry? = nil,
        usesWordNotes: Bool = true, onParagraph: @escaping @Sendable (ParagraphHelp) -> Void = { _ in }
    ) async throws -> Answer {
        var mentions = Mentions()
        var request = try request(
            for: paragraphs, of: message, kind: kind, usesWordNotes: usesWordNotes, mentions: &mentions)
        request.retry = retry
        let originals = Dictionary(uniqueKeysWithValues: paragraphs.map { ($0.id, $0) })
        // Pinglish is rebuilt around the original text, which still has the names in it.
        let tidy: @Sendable (ParagraphHelp) -> ParagraphHelp = { [mentions] help in
            if let readings = help.readings, let paragraph = originals[help.id] { return paragraph.pinglish(readings) }
            var help = help
            help.text = mentions.restore(in: help.text)
            return help
        }
        let isComplete: (ParagraphHelp) -> Bool = { kind == .english || $0.readings != nil }

        let response = try await translator.translate(request) { onParagraph(tidy($0)) }
        var found = Dictionary(response.paragraphs.map { ($0.id, tidy($0)) }) { $1 }
        // Now and then a paragraph is missing, or its readings don't match its words. Ask once more for those.
        let unfinished = request.paragraphs.filter { !(found[$0.id].map(isComplete) ?? false) }
        if !unfinished.isEmpty {
            request.paragraphs = unfinished
            request.retry = nil
            for help in try await translator.translate(request, onParagraph: { onParagraph(tidy($0)) }).paragraphs {
                found[help.id] = tidy(help)
            }
        }
        return Answer(help: found, model: response.model, verdict: response.verdict)
    }

    private func request(
        for paragraphs: [Paragraph], of message: Message, kind: HelpKind, usesWordNotes: Bool, mentions: inout Mentions
    ) throws -> TranslationRequest {
        var request = TranslationRequest(
            kind: kind,
            paragraphs: paragraphs.map { Paragraph(id: $0.id, text: mentions.hide(in: $0.text)) })
        if paragraphs.count < message.paragraphs.count { request.wholeMessage = mentions.hide(in: message.text) }
        if usesWordNotes {
            request.wordNotes = try store.wordNotes(for: paragraphs.map(\.text).joined(separator: "\n"))
        }
        // Channel posts stand on their own. Chat replies often mean nothing without what's around them.
        guard message.content.authorID != nil else { return request }

        var speakers: [Int64?] = []
        func neighbour(_ message: Message) -> TranslationRequest.Neighbour {
            let author = message.content.authorID
            if !speakers.contains(author) { speakers.append(author) }
            let position = speakers.firstIndex(of: author) ?? 0
            let letter = position < 26 ? String(UnicodeScalar(UInt8(65 + position))) : "\(position)"
            return .init(speaker: letter, text: mentions.hide(in: String(message.text.prefix(400))))
        }
        let content = message.content
        let before = try store.messages(chatID: content.chatID, before: content.number, limit: 6)
        let after = try store.messages(chatID: content.chatID, after: content.number, limit: 4)
        request.before = before.filter { !$0.text.isEmpty }.map(neighbour)
        request.speaker = neighbour(message).speaker
        request.after = after.filter { !$0.text.isEmpty }.map(neighbour)
        if let number = content.replyTo, let original = try store.message(chatID: content.chatID, number: number) {
            request.replyingTo = neighbour(original)
        }
        return request
    }
}
