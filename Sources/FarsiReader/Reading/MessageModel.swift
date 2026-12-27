import Foundation
import Observation
import ReaderCore

/// One message on screen, with whatever help is open for it.
@Observable
final class MessageModel: Identifiable {
    /// The Pinglish or English of a message.
    struct Help: Equatable {
        var isShown = false
        var isWorking = false
        var paragraphs: [Int: ParagraphHelp] = [:]
        /// Every saved version, oldest first, and the one in use.
        var versions: [Translation] = []
        var current: Translation?
        var problem: String?
    }

    let id: Message.ID
    private(set) var message: Message
    private(set) var paragraphs: [Paragraph]
    /// The message this one replies to, if it has been saved.
    let original: Message?
    private var help: [HelpKind: Help] = [:]

    @ObservationIgnored private let store: ReaderStore
    @ObservationIgnored private let desk: TranslationDesk

    init(message: Message, store: ReaderStore, desk: TranslationDesk) {
        id = message.id
        self.message = message
        paragraphs = message.paragraphs
        original = message.content.replyTo.flatMap { try? store.message(chatID: message.content.chatID, number: $0) }
        self.store = store
        self.desk = desk
    }

    subscript(kind: HelpKind) -> Help {
        get { help[kind, default: Help()] }
        set { help[kind, default: Help()] = newValue }
    }

    var isShowingHelp: Bool { HelpKind.allCases.contains { self[$0].isShown } }

    /// Takes in an edit, or a correction made with the `farsi` tool.
    func update(_ message: Message) {
        if self.message != message {
            self.message = message
            paragraphs = message.paragraphs
        }
        for kind in HelpKind.allCases where self[kind].isShown && !self[kind].isWorking { load(kind) }
    }

    func toggle(_ kind: HelpKind) async {
        markOpen()
        if self[kind].isShown {
            self[kind].isShown = false
        } else {
            self[kind].isShown = true
            await fill(kind)
        }
    }

    /// Shows the saved version, or asks for a translation if there isn't one.
    func fill(_ kind: HelpKind) async {
        guard !self[kind].isWorking else { return }
        load(kind)
        guard self[kind].current == nil else { return }
        await work(on: kind) {
            // Paragraphs appear as they arrive, so a long post needn't be waited for.
            _ = try await self.desk.translate(self.message, into: kind) { paragraph in
                Task { @MainActor in self.receive(paragraph, for: kind) }
            }
        }
    }

    func tryAgain(_ kind: HelpKind, note: String) async {
        guard let current = self[kind].current else { return }
        markOpen()
        let note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        await work(on: kind) {
            _ = try await self.desk.retry(current, of: self.message, readerNote: note.isEmpty ? nil : note)
        }
    }

    func use(_ version: Translation) {
        do {
            try store.use(version)
            load(version.kind)
        } catch {
            self[version.kind].problem = error.localizedDescription
        }
    }

    private func work(on kind: HelpKind, _ ask: () async throws -> Void) async {
        self[kind].isWorking = true
        self[kind].problem = nil
        do {
            try await ask()
            self[kind].isWorking = false
            load(kind)
        } catch {
            self[kind].isWorking = false
            self[kind].problem = error.localizedDescription
        }
    }

    private func receive(_ paragraph: ParagraphHelp, for kind: HelpKind) {
        // The finished version replaces these, so late ones are dropped.
        guard self[kind].isWorking else { return }
        self[kind].paragraphs[paragraph.id] = paragraph
    }

    private func load(_ kind: HelpKind) {
        do {
            var help = self[kind]
            help.versions = try store.versions(of: message, kind: kind)
            help.current = try store.currentTranslation(of: message, kind: kind)
            help.paragraphs = Dictionary(uniqueKeysWithValues: (help.current?.paragraphs ?? []).map { ($0.id, $0) })
            if help != self[kind] { self[kind] = help }
        } catch {
            self[kind].problem = error.localizedDescription
        }
    }

    /// Lets the `farsi` tool find "the message I've got open".
    private func markOpen() {
        try? store.setOpenMessage(id)
    }
}
