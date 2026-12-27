import Foundation

/// Gets help for a message: gathers what the translator needs, checks the answer and saves it.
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

    /// Translates a message for the first time and saves the result.
    public func translate(
        _ message: Message, into kind: HelpKind, onParagraph: @escaping @Sendable (ParagraphHelp) -> Void = { _ in }
    ) async throws -> Translation {
        let response = try await answer(for: message, kind: kind, retry: nil, onParagraph: onParagraph)
        return try store.addTranslation(
            for: message, kind: kind, paragraphs: response.paragraphs, maker: .first, model: response.model)
    }

    /// Looks again at a translation the reader doubts. The answer is saved even if nothing changed,
    /// so the explanation stays with it.
    public func retry(_ translation: Translation, of message: Message, readerNote: String?) async throws -> Translation {
        let retry = TranslationRequest.Retry(earlier: translation.paragraphs, readerNote: readerNote)
        let response = try await answer(for: message, kind: translation.kind, retry: retry) { _ in }
        let changed = response.verdict?.changed ?? true
        if changed {
            for lesson in response.verdict?.lessons ?? [] {
                try store.remember(word: lesson.word, note: lesson.note)
            }
        }
        return try store.addTranslation(
            for: message, kind: translation.kind, paragraphs: changed ? response.paragraphs : translation.paragraphs,
            maker: .retry, model: response.model, readerNote: readerNote, explanation: response.verdict?.explanation)
    }

    /// Translates without saving or using word notes, to see whether a model or prompt still gets
    /// a corrected message right by itself.
    public func rehearse(_ message: Message, into kind: HelpKind) async throws -> [ParagraphHelp] {
        try await answer(for: message, kind: kind, retry: nil, usesWordNotes: false) { _ in }.paragraphs
    }

    private func answer(
        for message: Message, kind: HelpKind, retry: TranslationRequest.Retry?, usesWordNotes: Bool = true,
        onParagraph: @escaping @Sendable (ParagraphHelp) -> Void
    ) async throws -> TranslationResponse {
        var mentions = Mentions()
        var request = try request(for: message, kind: kind, usesWordNotes: usesWordNotes, mentions: &mentions)
        request.retry = retry
        let paragraphs = Dictionary(uniqueKeysWithValues: message.paragraphs.map { ($0.id, $0) })
        // Pinglish is rebuilt around the original text, which still has the names in it.
        let tidy: @Sendable (ParagraphHelp) -> ParagraphHelp = { [mentions] help in
            if let readings = help.readings, let paragraph = paragraphs[help.id] { return paragraph.pinglish(readings) }
            var help = help
            help.text = mentions.restore(in: help.text)
            return help
        }
        let isComplete: (ParagraphHelp) -> Bool = { kind == .english || $0.readings != nil }

        var response = try await translator.translate(request) { onParagraph(tidy($0)) }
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
        response.paragraphs = found.values.sorted { $0.id < $1.id }
        guard response.paragraphs.count == message.paragraphs.count(where: \.hasPersian) else { throw Problem.incomplete }
        return response
    }

    private func request(
        for message: Message, kind: HelpKind, usesWordNotes: Bool, mentions: inout Mentions
    ) throws -> TranslationRequest {
        var request = TranslationRequest(
            kind: kind,
            paragraphs: message.paragraphs.filter(\.hasPersian).map {
                Paragraph(id: $0.id, text: mentions.hide(in: $0.text))
            })
        if usesWordNotes { request.wordNotes = try store.wordNotes(for: message.text) }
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
