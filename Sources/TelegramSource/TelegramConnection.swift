import Foundation
import ReaderCore
@preconcurrency import TDLibKit

/// The only file that talks to Telegram's library.
///
/// The app reads and never writes, so nothing here can send, delete, react, join or mark messages
/// as read. `ReadOnlyTests` fails if a call is added that isn't on its list.
final class TelegramConnection: @unchecked Sendable {
    enum Event: Sendable {
        case login(LoginStep)
        case online(Bool)
        case chat(ReaderCore.ChatEvent)
        case closed
    }

    // One for the whole app, as only one thread may listen to the library.
    private nonisolated(unsafe) static let manager = TDLibClientManager()

    let events: AsyncStream<Event>
    private let client: TDLibClient
    private let names = NameCache()

    init() {
        let (stream, continuation) = AsyncStream.makeStream(of: Event.self)
        events = stream
        client = Self.manager.createClient { data, client in
            guard let update = try? client.decoder.decode(Update.self, from: data) else { return }
            Self.handle(update, client, continuation)
        }
        // Errors only, so that nothing private is written to the system log.
        _ = try? client.execute(query: DTO(SetLogVerbosityLevel(newVerbosityLevel: 1)))
    }

    private static func handle(
        _ update: Update, _ client: TDLibClient, _ continuation: AsyncStream<Event>.Continuation
    ) {
        switch update {
        case .updateAuthorizationState(let update):
            if case .authorizationStateClosed = update.authorizationState {
                continuation.yield(.closed)
                continuation.finish()
            } else {
                continuation.yield(.login(LoginStep(update.authorizationState)))
            }
        case .updateConnectionState(let update):
            switch update.state {
            case .connectionStateReady, .connectionStateUpdating: continuation.yield(.online(true))
            default: continuation.yield(.online(false))
            }
        case .updateNewMessage(let update):
            let new = update.message
            guard let message = MessageReader.message(new) else { return }
            continuation.yield(.chat(.new(message)))
            guard MessageReader.isCutShort(new.content) else { return }
            Task { await sendRest(of: new.id, in: new.chatId, client, continuation) }
        case .updateMessageContent(let update):
            guard let content = MessageReader.content(update.newContent) else { return }
            continuation.yield(
                .chat(
                    .edited(
                        chatID: update.chatId, number: update.messageId, text: content.text,
                        attachment: content.attachment)))
            guard MessageReader.isCutShort(update.newContent) else { return }
            Task { await sendRest(of: update.messageId, in: update.chatId, client, continuation) }
        case .updateDeleteMessages(let update):
            guard update.isPermanent, !update.fromCache else { return }
            continuation.yield(.chat(.deleted(chatID: update.chatId, numbers: update.messageIds)))
        default: break
        }
    }

    /// Long formatted posts arrive cut short. The whole text follows as if it were an edit.
    private static func sendRest(
        of number: Int64, in chatID: Int64, _ client: TDLibClient, _ continuation: AsyncStream<Event>.Continuation
    ) async {
        guard let whole = try? await client.getFullRichMessage(chatId: chatID, messageId: number) else { return }
        let text = MessageReader.plainText(of: whole)
        continuation.yield(.chat(.edited(chatID: chatID, number: number, text: text, attachment: nil)))
    }
}

// MARK: - Signing in and out

extension TelegramConnection {
    func start(appID: TelegramAppID, databaseKey: Data) async throws {
        try AppFolder.create(AppFolder.telegram)
        _ = try await client.setTdlibParameters(
            apiHash: appID.hash,
            apiId: appID.id,
            applicationVersion: "0.1",
            databaseDirectory: AppFolder.telegram.path(percentEncoded: false),
            databaseEncryptionKey: databaseKey,
            deviceModel: "Mac",
            filesDirectory: nil,
            systemLanguageCode: "en",
            systemVersion: nil,
            useChatInfoDatabase: true,
            useFileDatabase: false,
            useMessageDatabase: false,
            useSecretChats: false,
            useTestDc: false)
        // Reading here shouldn't show the reader as online.
        _ = try? await client.setOption(name: "online", value: .optionValueBoolean(.init(value: false)))
    }

    func submit(phoneNumber: String) async throws {
        _ = try await client.setAuthenticationPhoneNumber(phoneNumber: phoneNumber, settings: nil)
    }

    func submit(code: String) async throws {
        _ = try await client.checkAuthenticationCode(code: code)
    }

    func submit(emailCode: String) async throws {
        _ = try await client.checkAuthenticationEmailCode(code: .emailAddressAuthenticationCode(.init(code: emailCode)))
    }

    func submit(password: String) async throws {
        _ = try await client.checkAuthenticationPassword(password: password)
    }

    func resendCode() async throws {
        _ = try await client.resendAuthenticationCode(reason: nil)
    }

    func signOut() async throws {
        _ = try await client.logOut()
    }

    func close() async throws {
        _ = try await client.close()
    }
}

// MARK: - Reading

extension TelegramConnection {
    /// The channels and groups the account is in, most recent first.
    func joinedChats() async throws -> [ReaderCore.Chat] {
        var found: [ReaderCore.Chat] = []
        for list in [ChatList.chatListMain, .chatListArchive] {
            // Stops with an error once everything has been loaded.
            for _ in 0..<20 {
                do { _ = try await client.loadChats(chatList: list, limit: 100) } catch { break }
            }
            let ids = try await client.getChats(chatList: list, limit: 2000).chatIds
            for id in ids {
                let chat = try await client.getChat(chatId: id)
                if let kind = kind(of: chat) { found.append(.init(id: chat.id, title: chat.title, kind: kind)) }
            }
        }
        return found
    }

    func find(_ link: ChatLink) async throws -> ReaderCore.Chat {
        guard let target = link.target else { throw TelegramProblem.notALink }
        var chat: TDLibKit.Chat
        switch target {
        case .username(let name):
            chat = try await client.searchPublicChat(username: name)
        case .privateNumber(let number):
            chat = try await privateChat(number)
        case .invitation(let invitation):
            let info = try await client.checkChatInviteLink(inviteLink: invitation)
            guard info.chatId != 0 else { throw TelegramProblem.notJoined }
            chat = try await client.getChat(chatId: info.chatId)
        }
        if link.wantsComments {
            guard case .chatTypeSupergroup(let type) = chat.type,
                case let linked = try await client.getSupergroupFullInfo(supergroupId: type.supergroupId).linkedChatId,
                linked != 0
            else { throw TelegramProblem.noComments }
            chat = try await client.getChat(chatId: linked)
        }
        guard let kind = kind(of: chat) else { throw TelegramProblem.notAGroup }
        return .init(id: chat.id, title: chat.title, kind: kind, link: link)
    }

    private func privateChat(_ number: Int64) async throws -> TDLibKit.Chat {
        // Telegram's own numbering for groups and channels.
        let id = -1_000_000_000_000 - number
        if let chat = try? await client.getChat(chatId: id) { return chat }
        _ = try await joinedChats()
        do { return try await client.getChat(chatId: id) } catch { throw TelegramProblem.notJoined }
    }

    /// Makes sure the library knows about a chat, which it may not after signing in afresh.
    func prepare(_ chat: ReaderCore.Chat) async throws {
        if (try? await client.getChat(chatId: chat.id)) != nil { return }
        if let link = chat.link {
            _ = try await find(link)
        } else {
            _ = try await joinedChats()
        }
    }

    /// The messages straight after `number`. Telegram counts back from the newest, so this asks for a page
    /// ending `count` further on, and then for whatever is left between that and `number`.
    func newer(chatID: Int64, after number: Int64, count: Int) async throws -> NewerPage {
        let count = min(count, 99)
        var found =
            try await client.getChatHistory(
                chatId: chatID, fromMessageId: number, limit: count + 1, offset: -count, onlyLocal: false
            ).messages ?? []
        for _ in 0..<12 {
            guard let lowest = found.map(\.id).min(), lowest > number else { break }
            let batch =
                try await client.getChatHistory(
                    chatId: chatID, fromMessageId: lowest, limit: 100, offset: 0, onlyLocal: false
                ).messages ?? []
            let new = batch.filter { $0.id < lowest }
            guard !new.isEmpty else { break }
            found += new
        }
        let newer = found.filter { $0.id > number }
        let highest = newer.map(\.id).max()
        let last = try await client.getChat(chatId: chatID).lastMessage?.id
        return NewerPage(
            messages: await read(newer), highestNumber: highest,
            reachesNewest: highest.map { $0 >= last ?? .max } ?? true)
    }

    func history(chatID: Int64, before number: Int64?, count: Int) async throws -> MessagePage {
        var found: [TDLibKit.Message] = []
        var position = number ?? 0
        // Telegram often returns fewer than asked for, sometimes only one.
        for _ in 0..<12 where found.count < count {
            let batch =
                try await client.getChatHistory(
                    chatId: chatID, fromMessageId: position, limit: min(100, count), offset: 0, onlyLocal: false
                ).messages ?? []
            let new = batch.filter { position == 0 || $0.id < position }
            guard let lowest = new.map(\.id).min() else {
                return await page(found, reachesStart: true)
            }
            found += new
            position = lowest
        }
        return await page(found, reachesStart: false)
    }

    private func page(_ messages: [TDLibKit.Message], reachesStart: Bool) async -> MessagePage {
        MessagePage(messages: await read(messages), lowestNumber: messages.map(\.id).min(), reachesStart: reachesStart)
    }

    private func read(_ messages: [TDLibKit.Message]) async -> [IncomingMessage] {
        var result: [IncomingMessage] = []
        for message in messages {
            guard var read = MessageReader.message(message) else { continue }
            if MessageReader.isCutShort(message.content),
                let whole = try? await client.getFullRichMessage(chatId: message.chatId, messageId: message.id)
            {
                read.text = MessageReader.plainText(of: whole)
            }
            result.append(await named(read))
        }
        return result
    }

    /// Adds who wrote a message, which Telegram gives separately.
    func named(_ message: IncomingMessage) async -> IncomingMessage {
        guard let id = message.authorID else { return message }
        var result = message
        let author = await names.author(id) { [self] in
            // People have positive numbers; groups and channels have negative ones.
            if id < 0 { return (try? await client.getChat(chatId: id)).map { .init(name: $0.title, isBot: false) } }
            guard let user = try? await client.getUser(userId: id) else { return nil }
            var isBot = false
            if case .userTypeBot = user.type { isBot = true }
            let name = "\(user.firstName) \(user.lastName)".trimmingCharacters(in: .whitespaces)
            return .init(name: name.isEmpty ? "Deleted account" : name, isBot: isBot)
        }
        result.authorName = author?.name
        result.isBot = author?.isBot ?? false
        return result
    }

    private func kind(of chat: TDLibKit.Chat) -> ReaderCore.Chat.Kind? {
        switch chat.type {
        case .chatTypeBasicGroup: .group
        case .chatTypeSupergroup(let type): type.isChannel ? .channel : .group
        case .chatTypePrivate, .chatTypeSecret: nil
        }
    }
}
