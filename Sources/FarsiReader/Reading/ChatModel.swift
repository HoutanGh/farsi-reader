import Foundation
import Observation
import ReaderCore

/// The chat being read: the messages on screen, and loading more of them.
///
/// Only so many messages are ever on screen, as each one takes memory and time to draw and a busy
/// group has hundreds a day. Scrolling loads more at one end and lets go of the other. Nothing is
/// deleted by this: every message stays saved.
@Observable
final class ChatModel: Identifiable {
    let chat: Chat
    private(set) var messages: [MessageModel] = []
    private(set) var isLoadingOlder = false
    private(set) var isLoadingNewer = false
    private(set) var isRefreshing = false
    private(set) var reachesStart = false
    /// Whether there are saved messages before or after those on screen.
    private(set) var hasOlderSaved = false
    private(set) var hasNewer = false
    /// Why messages couldn't be fetched. Saved ones can still be read.
    private(set) var problem: String?
    /// Bots' messages are kept out of sight unless the reader asks for them.
    var showsBots: Bool

    @ObservationIgnored private let store: ReaderStore
    @ObservationIgnored private let source: any MessageSource
    @ObservationIgnored private let desk: TranslationDesk
    /// The saved messages on screen are those from here to `highestNumber`.
    ///
    /// Saved messages can have gaps, since Telegram doesn't pass on everything sent while the Mac was
    /// asleep. So each page is asked for again from Telegram as it's scrolled to, even if it's saved.
    @ObservationIgnored private var lowestNumber: Int64 = .max
    /// Nil while the reader is at the newest message, so that new ones appear as they arrive.
    @ObservationIgnored private var highestNumber: Int64?
    /// Messages that were let go with help open, so that it's still open when they come back.
    @ObservationIgnored private var letGoWithHelp: [Message.ID: MessageModel] = [:]

    /// A channel's posts are long, and a whole page has to be laid out at once.
    private var pageSize: Int { chat.kind == .channel ? 15 : 40 }
    /// The most messages to have on screen.
    var limit: Int { pageSize * 3 }

    init(
        chat: Chat, store: ReaderStore, source: any MessageSource, desk: TranslationDesk,
        showsBots: Bool = UserDefaults.standard.bool(forKey: Preferences.showsBots)
    ) {
        self.chat = chat
        self.store = store
        self.source = source
        self.desk = desk
        self.showsBots = showsBots
        // What was saved last time shows at once, while Telegram is asked for anything newer.
        try? showNewestSaved()
    }

    // MARK: - Where the reader is

    private var isAtNewest: Bool { highestNumber == nil }

    /// Takes in whether the reader is at the bottom of what's on screen, and returns whether that's
    /// the newest message. There, new messages appear as they arrive. Elsewhere they wait below.
    @discardableResult
    func readerIs(atBottom: Bool) -> Bool {
        if atBottom, !hasNewer {
            highestNumber = nil
        } else if isAtNewest {
            highestNumber = messages.last?.message.content.number
        }
        return isAtNewest
    }

    /// Leaves the place being read for the newest message.
    func goToNewest() async {
        try? showNewestSaved()
        await refresh()
    }

    private func showNewestSaved() throws {
        highestNumber = nil
        reachesStart = false
        lowestNumber = try store.messages(chatID: chat.id, limit: pageSize).first?.content.number ?? .max
        try reload()
    }

    // MARK: - Loading

    /// Fetches the newest messages. A reader who is further up stays there.
    func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        do {
            let page = try await source.messages(in: chat, before: nil, count: pageSize)
            try store.save(page.messages)
            problem = nil
            if isAtNewest, let lowest = page.lowestNumber {
                // Only this page, as there may be a gap before it. The rest loads on scrolling up.
                lowestNumber = lowest
                reachesStart = page.reachesStart
            }
            try reload()
        } catch {
            problem = error.localizedDescription
        }
    }

    func loadOlder() async {
        guard !isLoadingOlder, !isLoadingNewer, !isRefreshing, !reachesStart, lowestNumber != .max else { return }
        isLoadingOlder = true
        defer { isLoadingOlder = false }
        let start = lowestNumber
        // Carries on past pages that are all bots, or nothing would appear to happen.
        for _ in 0..<5 where messages.count(where: { isVisible($0.message) && number($0) < start }) < 10 && !reachesStart {
            let before = lowestNumber
            do {
                let page = try await source.messages(in: chat, before: before, count: pageSize)
                try store.save(page.messages)
                guard lowestNumber == before else { return }
                lowestNumber = min(before, page.lowestNumber ?? before)
                reachesStart = page.reachesStart
                problem = nil
            } catch {
                // Without Telegram, older saved messages are better than none.
                problem = error.localizedDescription
                let saved = try? store.messages(chatID: chat.id, before: before, limit: pageSize)
                guard let first = saved?.first, lowestNumber == before else { return }
                lowestNumber = first.content.number
            }
            try? reload()
            if problem != nil { break }
        }
        await settle()
        let visible = messages.map(\.message).filter(isVisible)
        if !isAtNewest, visible.count > limit {
            highestNumber = visible[limit - 1].content.number
            try? reload()
        }
    }

    /// Loads what comes after the messages on screen, for a reader coming down from further up.
    func loadNewer() async {
        guard !isLoadingOlder, !isLoadingNewer, !isRefreshing, hasNewer, let end = highestNumber else { return }
        isLoadingNewer = true
        defer { isLoadingNewer = false }
        var through = Int64.max
        do {
            let page = try await source.newerMessages(in: chat, after: end, count: pageSize)
            try store.save(page.messages)
            if !page.reachesNewest { through = page.highestNumber ?? end }
            problem = nil
        } catch {
            problem = error.localizedDescription
        }
        guard highestNumber == end, let saved = try? store.messages(chatID: chat.id, after: end, limit: pageSize) else {
            return
        }
        let next = saved.filter { $0.content.number <= through }
        highestNumber = next.last?.content.number ?? (through == .max ? end : through)
        try? reload()
        await settle()
        let visible = messages.map(\.message).filter(isVisible)
        if visible.count > limit {
            lowestNumber = visible[visible.count - limit].content.number
            reachesStart = false
            try? reload()
            await settle()
        }
    }

    /// Gives the view time to lay out a change and move to where the reader was. Messages are added at one
    /// end and let go at the other one after the other, as the view only notices a change in height.
    private func settle() async {
        try? await Task.sleep(for: .milliseconds(170))
    }

    // MARK: - What's on screen

    /// Reads the messages again after something has been saved.
    func reload() throws {
        guard lowestNumber != .max else {
            // The first message of an empty chat has nothing to be added to.
            if let first = try store.messages(chatID: chat.id, limit: 1).first {
                lowestNumber = first.content.number
                try reload()
            }
            return
        }
        var saved = try store.messages(chatID: chat.id, from: lowestNumber, through: highestNumber ?? .max)
        let visible = saved.filter(isVisible)
        if isAtNewest, visible.count > limit {
            lowestNumber = visible[visible.count - pageSize].content.number
            reachesStart = false
            saved.removeAll { $0.content.number < lowestNumber }
        }
        hasOlderSaved = try !store.messages(chatID: chat.id, before: lowestNumber, limit: 1).isEmpty
        hasNewer = try highestNumber.map { try !store.messages(chatID: chat.id, after: $0, limit: 1).isEmpty } ?? false
        show(saved)
    }

    /// Keeps the model of each message already on screen, so open Pinglish and English stay open.
    private func show(_ saved: [Message]) {
        let current = Dictionary(uniqueKeysWithValues: messages.map { ($0.id, $0) })
        let kept = Set(saved.map(\.id))
        for message in messages where !kept.contains(message.id) && message.hasHelp {
            letGoWithHelp[message.id] = message
        }
        messages = saved.map { message in
            guard let known = current[message.id] ?? letGoWithHelp.removeValue(forKey: message.id) else {
                return MessageModel(message: message, store: store, desk: desk)
            }
            known.update(message)
            return known
        }
    }

    private func isVisible(_ message: Message) -> Bool { showsBots || !message.content.isBot }

    private func number(_ message: MessageModel) -> Int64 { message.message.content.number }
}
