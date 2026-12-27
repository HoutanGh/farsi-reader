import Foundation

/// A Telegram link or username, as pasted by the reader.
public struct ChatLink: Hashable, Sendable {
    public enum Target: Hashable, Sendable {
        /// A public channel or group, by username.
        case username(String)
        /// A private group or channel, by the number in links such as t.me/c/123/456.
        case privateNumber(Int64)
        /// An invitation, as a whole link.
        case invitation(String)
    }

    public var text: String
    /// Whether to open the group behind a channel's comments instead of the channel.
    public var wantsComments: Bool

    public init(text: String, wantsComments: Bool = false) {
        self.text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        self.wantsComments = wantsComments
    }

    /// What the link points to, or nil if it isn't a Telegram link.
    public var target: Target? {
        var rest = text[...]
        for prefix in ["https://", "http://", "www."] where rest.lowercased().hasPrefix(prefix) {
            rest = rest.dropFirst(prefix.count)
        }
        let hosts = ["t.me/", "telegram.me/", "telegram.dog/"]
        if let host = hosts.first(where: { rest.lowercased().hasPrefix($0) }) {
            rest = rest.dropFirst(host.count)
        } else if rest.hasPrefix("@") {
            rest = rest.dropFirst()
        } else if rest.contains(where: { "/.: ".contains($0) }) {
            return nil
        }
        let path = rest.prefix { $0 != "?" && $0 != "#" }
        var parts = path.split(separator: "/").map(String.init)
        if parts.first == "s" { parts.removeFirst() }
        guard let first = parts.first else { return nil }
        if first == "c" {
            return parts.dropFirst().first.flatMap(Int64.init).map(Target.privateNumber)
        }
        if first.hasPrefix("+") {
            return .invitation("https://t.me/\(first)")
        }
        if first == "joinchat", parts.count > 1 {
            return .invitation("https://t.me/joinchat/\(parts[1])")
        }
        guard first.wholeMatch(of: /[A-Za-z][A-Za-z0-9_]{3,31}/) != nil else { return nil }
        return .username(first)
    }
}
