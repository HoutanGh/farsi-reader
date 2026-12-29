import Foundation
import Observation
import ReaderCore

/// One message on screen.
@Observable
final class MessageModel: Identifiable {
    let id: Message.ID
    private(set) var message: Message
    private(set) var paragraphs: [ParagraphModel]
    /// The message this one replies to, if it has been saved.
    let original: Message?

    @ObservationIgnored private let store: ReaderStore
    @ObservationIgnored private let desk: TranslationDesk

    init(message: Message, store: ReaderStore, desk: TranslationDesk) {
        id = message.id
        self.message = message
        paragraphs = message.paragraphs.map { ParagraphModel(paragraph: $0, of: message, store: store, desk: desk) }
        original = message.content.replyTo.flatMap { try? store.message(chatID: message.content.chatID, number: $0) }
        self.store = store
        self.desk = desk
    }

    /// Takes in an edit, or a correction made with the `farsi` tool.
    func update(_ message: Message) {
        if self.message.text != message.text {
            paragraphs = message.paragraphs.map { paragraph in
                paragraphs.first { $0.paragraph.text == paragraph.text }?.moved(to: paragraph, of: message)
                    ?? ParagraphModel(paragraph: paragraph, of: message, store: store, desk: desk)
            }
        }
        if self.message != message { self.message = message }
        for paragraph in paragraphs { paragraph.reload() }
    }

    /// Whether any help is open or on its way.
    var hasHelp: Bool {
        paragraphs.contains { paragraph in
            HelpKind.allCases.contains { paragraph[$0].isShown || paragraph[$0].isWorking }
        }
    }

    /// Whether every Persian paragraph has this kind of help open.
    func isShowingAll(_ kind: HelpKind) -> Bool {
        paragraphs.allSatisfy { !$0.paragraph.hasPersian || $0[kind].isShown }
    }

    /// Opens or closes help for the whole message. What's missing is asked for all at once.
    func toggleAll(_ kind: HelpKind) async {
        let persian = paragraphs.filter(\.paragraph.hasPersian)
        if isShowingAll(kind) {
            for paragraph in persian { paragraph[kind].isShown = false }
            return
        }
        for paragraph in persian where !paragraph[kind].isWorking {
            paragraph.load(kind)
            paragraph[kind].isShown = true
        }
        let missing = persian.filter { $0[kind].current == nil && !$0[kind].isWorking }
        guard !missing.isEmpty else { return }
        for paragraph in missing {
            paragraph[kind].isWorking = true
            paragraph[kind].problem = nil
        }
        var problem: String?
        do {
            // Paragraphs appear as they arrive, so a long post needn't be waited for.
            try await desk.translate(missing.map(\.paragraph), of: message, into: kind) { help in
                Task { @MainActor in
                    guard let paragraph = missing.first(where: { $0.id == help.id }), paragraph[kind].isWorking else { return }
                    paragraph[kind].text = help
                }
            }
        } catch {
            problem = error.localizedDescription
        }
        for paragraph in missing {
            paragraph[kind].isWorking = false
            paragraph.load(kind)
            if paragraph[kind].current == nil { paragraph[kind].problem = problem }
        }
    }
}
