import Foundation
import Observation
import ReaderCore

/// The chat being read: the messages on screen, and loading more of them.
@Observable
final class ChatModel: Identifiable {
    let chat: Chat
    private(set) var messages: [MessageModel] = []
    private(set) var isLoadingOlder = false
    private(set) var isRefreshing = false
    private(set) var reachesStart = false
    /// Why new messages couldn't be fetched. Saved ones can still be read.
    private(set) var problem: String?

    @ObservationIgnored private let store: ReaderStore
    @ObservationIgnored private let source: any MessageSource
    @ObservationIgnored private let desk: TranslationDesk
    /// Everything from here on is on screen. Older saved messages may have gaps before them, so
    /// they only appear once Telegram has filled those in.
    @ObservationIgnored private var lowestNumber: Int64 = .max

    /// A channel's posts are long, and a whole page has to be laid out at once.
    private var pageSize: Int { chat.kind == .channel ? 15 : 40 }

    init(chat: Chat, store: ReaderStore, source: any MessageSource, desk: TranslationDesk) {
        self.chat = chat
        self.store = store
        self.source = source
        self.desk = desk
        // What was saved last time shows at once, while Telegram is asked for anything newer.
        if let saved = try? store.messages(chatID: chat.id, limit: pageSize) {
            lowestNumber = saved.first?.content.number ?? .max
            show(saved)
        }
    }

    /// Fetches whatever has arrived since the newest message on screen.
    func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        let newest = messages.last?.message.content.number
        do {
            var lowest: Int64 = .max
            var isJoined = false
            // A few pages at most. After a long time away, older messages load on scrolling instead.
            for _ in 0..<5 where !isJoined {
                let page = try await source.messages(
                    in: chat, before: lowest == .max ? nil : lowest, count: pageSize)
                try store.save(page.messages)
                lowest = min(lowest, page.lowestNumber ?? lowest)
                if page.reachesStart { reachesStart = true }
                isJoined = newest.map { lowest <= $0 } ?? true || page.reachesStart
            }
            lowestNumber = isJoined ? min(lowestNumber, lowest) : lowest
            problem = nil
            try reload()
        } catch {
            problem = error.localizedDescription
        }
    }

    func loadOlder(showingBots: Bool) async {
        guard !isLoadingOlder, !isRefreshing, !reachesStart, lowestNumber != .max else { return }
        isLoadingOlder = true
        defer { isLoadingOlder = false }
        do {
            // Carries on past pages that are all bots, or nothing would appear to happen.
            let earlier = visibleCount(showingBots)
            for _ in 0..<5 where visibleCount(showingBots) < earlier + 10 && !reachesStart {
                let page = try await source.messages(in: chat, before: lowestNumber, count: pageSize)
                try store.save(page.messages)
                lowestNumber = min(lowestNumber, page.lowestNumber ?? lowestNumber)
                reachesStart = page.reachesStart
                try reload()
            }
            problem = nil
            // The view holds its place while this is loading. The first wait ends once the new
            // messages are laid out, and the second gives the view time to move.
            try? await Task.sleep(for: .milliseconds(20))
            try? await Task.sleep(for: .milliseconds(150))
        } catch {
            // Without Telegram, older saved messages are better than none.
            problem = error.localizedDescription
            if let saved = try? store.messages(chatID: chat.id, before: lowestNumber, limit: pageSize),
                let first = saved.first
            {
                lowestNumber = first.content.number
                try? reload()
            }
        }
    }

    /// Reads the messages again after something has been saved.
    func reload() throws {
        guard lowestNumber != .max else { return }
        show(try store.messages(chatID: chat.id, from: lowestNumber))
    }

    /// Keeps the model of each message already on screen, so open Pinglish and English stay open.
    private func show(_ saved: [Message]) {
        let current = Dictionary(uniqueKeysWithValues: messages.map { ($0.id, $0) })
        messages = saved.map { message in
            guard let known = current[message.id] else { return MessageModel(message: message, store: store, desk: desk) }
            known.update(message)
            return known
        }
    }

    private func visibleCount(_ showingBots: Bool) -> Int {
        messages.count { showingBots || !$0.message.content.isBot }
    }
}
