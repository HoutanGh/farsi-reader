import Foundation
import Testing

/// Holds the app to its promise: it reads Telegram and never sends, joins or marks anything as read.
struct ReadOnlyTests {
    /// Every Telegram call the app may make. Add one only if it changes nothing in the account.
    private static let allowed: Set<String> = [
        // Signing in and out of this app.
        "setTdlibParameters", "setAuthenticationPhoneNumber", "checkAuthenticationCode",
        "checkAuthenticationEmailCode", "checkAuthenticationPassword", "resendAuthenticationCode", "logOut", "close",
        // Keeps the reader from showing as online, and the log quiet.
        "setOption", "execute",
        // Reading.
        "loadChats", "getChats", "getChat", "searchPublicChat", "checkChatInviteLink", "getSupergroupFullInfo",
        "getChatHistory", "getFullRichMessage", "getUser",
    ]

    private static let sources = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appending(path: "Sources")

    private static func swiftFiles(in folder: String) throws -> [URL] {
        let files = FileManager.default.enumerator(at: sources.appending(path: folder), includingPropertiesForKeys: nil)
        let found = (files?.allObjects as? [URL] ?? []).filter { $0.pathExtension == "swift" }
        try #require(!found.isEmpty)
        return found
    }

    @Test func `only calls Telegram to sign in and read`() throws {
        let file = Self.sources.appending(path: "TelegramSource/TelegramConnection.swift")
        let code = try String(contentsOf: file, encoding: .utf8)
        let calls = Set(code.matches(of: /\bclient\s*\.\s*(\w+)\s*\(/).map { String($0.1) })
        #expect(calls.contains("getChatHistory"))
        #expect(calls.subtracting(Self.allowed) == [])
        // `execute` can send any request, so it may only be used to quieten the log.
        #expect(code.matches(of: /DTO\(/).count == 1)
        #expect(code.contains("execute(query: DTO(SetLogVerbosityLevel("))
    }

    @Test func `no other file can call Telegram`() throws {
        for file in try Self.swiftFiles(in: ".") where file.lastPathComponent != "TelegramConnection.swift" {
            let code = try String(contentsOf: file, encoding: .utf8)
            #expect(!code.contains("TDLibClient"), "\(file.lastPathComponent)")
            #expect(code.firstMatch(of: /\bclient\s*\./) == nil, "\(file.lastPathComponent)")
        }
    }

    @Test(arguments: ["ReaderCore", "farsi"])
    func `the farsi tool has no way to reach Telegram`(folder: String) throws {
        for file in try Self.swiftFiles(in: folder) {
            let code = try String(contentsOf: file, encoding: .utf8)
            #expect(code.firstMatch(of: /import (TDLibKit|TelegramSource|Security)/) == nil, "\(file.lastPathComponent)")
        }
    }
}
