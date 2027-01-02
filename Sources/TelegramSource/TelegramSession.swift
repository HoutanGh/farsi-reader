import Foundation
import Observation
import ReaderCore

/// Signs in to Telegram and reads from it.
@MainActor
@Observable
public final class TelegramSession {
    public private(set) var step: LoginStep = .connecting
    public private(set) var isOnline = false
    /// Called for each message that arrives, changes or goes while the app is open.
    @ObservationIgnored public var onEvent: ((ChatEvent) -> Void)?

    @ObservationIgnored private var connection: TelegramConnection?
    @ObservationIgnored private var listening: Task<Void, Never>?

    public init() {}

    /// Connects, picking up an earlier sign-in if there is one.
    public func start() {
        guard connection == nil else { return }
        do {
            guard let data = try Keychain.read(.appID) else {
                step = .appID
                return
            }
            connect(try JSONDecoder().decode(TelegramAppID.self, from: data))
        } catch {
            step = .stuck(TelegramProblem(error).localizedDescription)
        }
    }

    private func connect(_ appID: TelegramAppID) {
        step = .connecting
        let connection = TelegramConnection()
        self.connection = connection
        Task {
            do {
                try await connection.start(appID: appID, databaseKey: Keychain.databaseKey())
            } catch {
                step = .stuck(TelegramProblem(error).localizedDescription)
            }
        }
        listening = Task {
            for await event in connection.events {
                switch event {
                case .login(let step): self.step = step
                case .online(let isOnline): self.isOnline = isOnline
                case .chat(.new(let message)): onEvent?(.new(await connection.named(message)))
                case .chat(let event): onEvent?(event)
                case .closed: break
                }
            }
            // Closed, after signing out or changing the app ID.
            if self.connection === connection {
                self.connection = nil
                isOnline = false
                start()
            }
        }
    }

    public func submit(appID: TelegramAppID) throws {
        try Keychain.save(JSONEncoder().encode(appID), as: .appID)
        start()
    }

    public func submit(phoneNumber: String) async throws {
        try await perform { try await $0.submit(phoneNumber: phoneNumber) }
    }

    public func submit(code: String) async throws {
        let isEmail = if case .emailCode = step { true } else { false }
        try await perform { isEmail ? try await $0.submit(emailCode: code) : try await $0.submit(code: code) }
    }

    public func submit(password: String) async throws {
        try await perform { try await $0.submit(password: password) }
    }

    public func resendCode() async throws {
        try await perform { try await $0.resendCode() }
    }

    /// Forgets the app ID, for when it was mistyped. Only makes sense before signing in.
    public func changeAppID() async throws {
        Keychain.remove(.appID)
        if connection == nil { start() } else { try await perform { try await $0.close() } }
    }

    /// Ends this app's sign-in, which also removes it from Telegram's list of devices.
    public func signOut() async throws {
        try await perform { try await $0.signOut() }
    }

    /// Lets the library finish saving before the app quits.
    public func close() async {
        guard let connection else { return }
        self.connection = nil
        try? await connection.close()
        await listening?.value
    }

    public func joinedChats() async throws -> [Chat] {
        try await perform { try await $0.joinedChats() }
    }

    public func find(_ link: ChatLink) async throws -> Chat {
        try await perform { try await $0.find(link) }
    }

    private func perform<Result: Sendable>(
        _ work: @Sendable (TelegramConnection) async throws -> Result
    ) async throws -> Result {
        guard let connection else { throw TelegramProblem.notSignedIn }
        do {
            return try await work(connection)
        } catch {
            throw TelegramProblem(error)
        }
    }
}

extension TelegramSession: MessageSource {
    public func messages(in chat: Chat, before number: Int64?, count: Int) async throws -> MessagePage {
        try await waitUntilReady()
        return try await perform {
            try await $0.prepare(chat)
            return try await $0.history(chatID: chat.id, before: number, count: count)
        }
    }

    public func newerMessages(in chat: Chat, after number: Int64, count: Int) async throws -> NewerPage {
        try await waitUntilReady()
        return try await perform {
            try await $0.prepare(chat)
            return try await $0.newer(chatID: chat.id, after: number, count: count)
        }
    }

    private func waitUntilReady() async throws {
        // An earlier sign-in takes a moment to pick up again after the app opens.
        while step == .connecting { try await Task.sleep(for: .milliseconds(50)) }
        guard step == .signedIn else { throw TelegramProblem.notSignedIn }
        // Without a connection, Telegram's library would wait for one however long it takes.
        for _ in 0..<60 where !isOnline { try await Task.sleep(for: .milliseconds(50)) }
        guard isOnline else { throw TelegramProblem.offline }
    }
}
