import Foundation

/// Everything a translator needs to know about one message, or part of it.
public struct TranslationRequest: Sendable {
    /// Another message in the same chat, to make sense of this one.
    public struct Neighbour: Sendable {
        /// A letter that tells people apart without naming them.
        public var speaker: String
        public var text: String
    }

    /// What to look at again, and why.
    public struct Retry: Sendable {
        public var earlier: [ParagraphHelp]
        public var readerNote: String?

        public init(earlier: [ParagraphHelp], readerNote: String?) {
            self.earlier = earlier
            self.readerNote = readerNote
        }
    }

    public var kind: HelpKind
    /// What to translate.
    public var paragraphs: [Paragraph]
    /// The whole message, when only part of it is to be translated.
    public var wholeMessage: String?
    public var speaker: String?
    public var before: [Neighbour] = []
    public var after: [Neighbour] = []
    public var replyingTo: Neighbour?
    public var wordNotes: [WordNote] = []
    public var retry: Retry?
}

/// What a translator gives back.
public struct TranslationResponse: Sendable {
    /// Its conclusion, when asked to look again.
    public struct Verdict: Sendable {
        public struct Lesson: Sendable {
            public var word: String
            public var note: String
        }

        public var changed: Bool
        public var explanation: String
        /// Words worth remembering for other messages.
        public var lessons: [Lesson]
    }

    public var paragraphs: [ParagraphHelp]
    public var model: String
    public var verdict: Verdict?
}

/// Turns Persian into Pinglish or English. The rest of the app doesn't know which service does it.
public protocol Translator: Sendable {
    /// `onParagraph` is called as each paragraph arrives. Paragraphs may be missing from the response.
    func translate(
        _ request: TranslationRequest, onParagraph: @escaping @Sendable (ParagraphHelp) -> Void
    ) async throws -> TranslationResponse
}
