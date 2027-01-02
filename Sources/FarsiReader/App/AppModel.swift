import Foundation
import Observation
import ReaderCore
import TelegramSource

/// Holds the app together: the saved library, Telegram and the chat being read.
@Observable
final class AppModel {
    /// The one model, once the library has opened.
    static private(set) var current: AppModel?

    let session = TelegramSession()
    private(set) var chats: [Chat] = []
    private(set) var requests: [ChatRequest] = []
    private(set) var openChat: ChatModel?
    var isAddingChat = false
    var problem: String?
    var hasProblem: Bool {
        get { problem != nil }
        set { if !newValue { problem = nil } }
    }

    @ObservationIgnored private let store: ReaderStore
    @ObservationIgnored private let desk: TranslationDesk
    @ObservationIgnored private let source: any MessageSource
    @ObservationIgnored private var outsideChanges: Int64 = 0

    init(source: (any MessageSource)? = nil) throws {
        store = try ReaderStore()
        desk = TranslationDesk(store: store, translator: ClaudeCodeTranslator())
        self.source = source ?? session
        chats = try store.chats()
        requests = try store.chatRequests()
        outsideChanges = try store.outsideChangeCount()
        session.onEvent = { [weak self] in self?.handle($0) }
        let last = Int64(UserDefaults.standard.string(forKey: Preferences.lastChat) ?? "")
        selection = chats.first { $0.id == last }?.id ?? chats.first?.id
        Self.current = self
    }

    // MARK: - Chats

    var selection: Chat.ID? {
        didSet {
            guard selection != oldValue || openChat == nil else { return }
            openChat = chats.first { $0.id == selection }.map {
                ChatModel(chat: $0, store: store, source: source, desk: desk)
            }
            UserDefaults.standard.set(selection.map(String.init), forKey: Preferences.lastChat)
        }
    }

    static func addChat() {
        current?.isAddingChat = true
    }

    func follow(_ chat: Chat) {
        attempt {
            try store.follow(chat)
            chats = try store.chats()
            selection = chat.id
        }
    }

    func unfollow(_ chat: Chat) {
        attempt {
            try store.unfollow(chat.id)
            chats = try store.chats()
            if selection == chat.id { selection = chats.first?.id }
        }
    }

    func remove(_ request: ChatRequest) {
        attempt {
            try store.removeRequest(request)
            requests = try store.chatRequests()
        }
    }

    /// Looks up the chats asked for with the `farsi` tool.
    func lookForRequestedChats(retryingAll: Bool) async {
        guard session.step == .signedIn else { return }
        for request in requests where retryingAll || request.problem == nil {
            do {
                let chat = try await session.find(request.link)
                try store.follow(chat)
                try store.removeRequest(request)
                chats = try store.chats()
                if selection == nil { selection = chat.id }
            } catch {
                attempt { try store.setProblem(error.localizedDescription, for: request) }
            }
        }
        attempt { requests = try store.chatRequests() }
    }

    // MARK: - Keeping up to date

    /// Called when signing in finishes, which includes each time the app opens.
    func signedIn() async {
        await openChat?.refresh()
        await lookForRequestedChats(retryingAll: true)
    }

    /// Called when the reader comes back to the app, and when the connection comes back.
    func catchUp() {
        guard session.step == .signedIn, let openChat else { return }
        Task { await openChat.refresh() }
    }

    /// Picks up what the `farsi` tool saves, within about a second.
    func watchForOutsideChanges() async {
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(1))
            guard let count = try? store.outsideChangeCount(), count != outsideChanges else { continue }
            outsideChanges = count
            attempt {
                chats = try store.chats()
                requests = try store.chatRequests()
                try openChat?.reload()
            }
            await lookForRequestedChats(retryingAll: false)
        }
    }

    private func handle(_ event: ChatEvent) {
        attempt {
            switch event {
            case .new(let message):
                guard chats.contains(where: { $0.id == message.chatID }) else { return }
                try store.save([message])
            case .edited(let chatID, let number, let text, let attachment):
                try store.updateText(chatID: chatID, number: number, text: text, attachment: attachment)
            case .deleted(let chatID, let numbers):
                try store.delete(chatID: chatID, numbers: numbers)
            }
            try openChat?.reload()
        }
    }

    private func attempt(_ work: () throws -> Void) {
        do { try work() } catch { problem = error.localizedDescription }
    }
}
