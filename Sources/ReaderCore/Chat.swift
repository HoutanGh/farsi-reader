import Foundation

/// A channel or group the reader follows.
public struct Chat: Identifiable, Hashable, Sendable {
    public enum Kind: String, Sendable {
        case channel, group
    }

    public let id: Int64
    public var title: String
    public var kind: Kind
    /// How the chat was found, so it can be found again after signing in afresh.
    public var link: ChatLink?

    public init(id: Int64, title: String, kind: Kind, link: ChatLink? = nil) {
        self.id = id
        self.title = title
        self.kind = kind
        self.link = link
    }
}
