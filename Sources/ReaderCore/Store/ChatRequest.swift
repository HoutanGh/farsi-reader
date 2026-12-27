import Foundation

/// A chat to follow, asked for with the `farsi` tool and looked up by the app.
public struct ChatRequest: Identifiable, Hashable, Sendable {
    public let id: Int64
    public var link: ChatLink
    /// Why it couldn't be found, once that's been tried.
    public var problem: String?
}
