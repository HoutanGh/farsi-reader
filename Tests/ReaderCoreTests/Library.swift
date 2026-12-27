import Foundation

@testable import ReaderCore

/// A new, empty library with one group and one channel, removed when the test ends.
final class Library {
    let folder = URL.temporaryDirectory.appending(path: "farsi-tests-\(UUID().uuidString)")
    let store: ReaderStore
    let group: Int64 = -1
    let channel: Int64 = -2

    init() throws {
        store = try ReaderStore(at: folder.appending(path: "library.sqlite"))
        try store.follow(Chat(id: group, title: "Group", kind: .group))
        try store.follow(Chat(id: channel, title: "Channel", kind: .channel))
    }

    deinit { try? FileManager.default.removeItem(at: folder) }

    /// A second connection, as the `farsi` tool has.
    func openAgain() throws -> ReaderStore {
        try ReaderStore(at: folder.appending(path: "library.sqlite"))
    }

    @discardableResult
    func add(_ text: String, number: Int64, author: Int64? = 7, replyTo: Int64? = nil) throws -> Message {
        let chat = author == nil ? channel : group
        try store.save([
            IncomingMessage(
                chatID: chat, number: number, date: Date(timeIntervalSince1970: Double(number)), authorID: author,
                authorName: author.map { "Name \($0)" }, replyTo: replyTo, text: text)
        ])
        return try store.message(chatID: chat, number: number)!
    }
}
