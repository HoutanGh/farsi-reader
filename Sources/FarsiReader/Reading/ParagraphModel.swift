import Foundation
import Observation
import ReaderCore

/// One paragraph on screen, with whatever help is open for it.
@Observable
final class ParagraphModel: Identifiable {
    /// The Pinglish or English of a paragraph.
    struct Help: Equatable {
        var isShown = false
        var isWorking = false
        var text: ParagraphHelp?
        /// Every saved version, oldest first, and the one in use.
        var versions: [Translation] = []
        var current: Translation?
        var problem: String?
    }

    let paragraph: Paragraph
    let message: Message
    var id: Paragraph.ID { paragraph.id }
    private var help: [HelpKind: Help]

    @ObservationIgnored private let store: ReaderStore
    @ObservationIgnored private let desk: TranslationDesk

    init(
        paragraph: Paragraph, of message: Message, store: ReaderStore, desk: TranslationDesk, help: [HelpKind: Help] = [:]
    ) {
        self.paragraph = paragraph
        self.message = message
        self.store = store
        self.desk = desk
        self.help = help
    }

    /// The same paragraph after its message has been edited, keeping open what was open.
    func moved(to paragraph: Paragraph, of message: Message) -> ParagraphModel {
        ParagraphModel(paragraph: paragraph, of: message, store: store, desk: desk, help: help)
    }

    subscript(kind: HelpKind) -> Help {
        get { help[kind, default: Help()] }
        set { help[kind, default: Help()] = newValue }
    }

    func toggle(_ kind: HelpKind) async {
        markOpen()
        if self[kind].isShown {
            self[kind].isShown = false
        } else {
            await show(kind)
        }
    }

    /// Shows the saved version, or asks for a translation if there isn't one.
    func show(_ kind: HelpKind) async {
        guard !self[kind].isWorking else { return }
        load(kind)
        self[kind].isShown = true
        guard self[kind].current == nil else { return }
        await work(on: kind) {
            try await self.desk.translate([self.paragraph], of: self.message, into: kind)
        }
    }

    func tryAgain(_ kind: HelpKind, note: String) async {
        guard let current = self[kind].current else { return }
        markOpen()
        let note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        await work(on: kind) {
            try await self.desk.retry(
                current, of: self.paragraph, in: self.message, readerNote: note.isEmpty ? nil : note)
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

    /// Takes in a correction made with the `farsi` tool.
    func reload() {
        for kind in HelpKind.allCases where self[kind].isShown && !self[kind].isWorking { load(kind) }
    }

    func load(_ kind: HelpKind) {
        do {
            var help = self[kind]
            help.versions = try store.versions(of: paragraph, in: message, kind: kind)
            help.current = try store.currentTranslation(of: paragraph, in: message, kind: kind)
            help.text = help.current.map { ParagraphHelp(id: id, text: $0.text, readings: $0.readings) }
            if help != self[kind] { self[kind] = help }
        } catch {
            self[kind].problem = error.localizedDescription
        }
    }

    private func work(on kind: HelpKind, _ ask: () async throws -> Void) async {
        self[kind].isWorking = true
        self[kind].problem = nil
        do { try await ask() } catch { self[kind].problem = error.localizedDescription }
        self[kind].isWorking = false
        load(kind)
    }

    /// Lets the `farsi` tool find "the paragraph I've got open".
    private func markOpen() {
        try? store.setOpenPlace(messageID: message.id, paragraph: id)
    }
}
