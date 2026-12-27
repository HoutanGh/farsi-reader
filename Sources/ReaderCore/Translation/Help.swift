import Foundation

/// The two kinds of help a reader can ask for.
public enum HelpKind: String, CaseIterable, Codable, Sendable {
    case pinglish, english
}

/// Help for one paragraph of a message.
public struct ParagraphHelp: Identifiable, Hashable, Codable, Sendable {
    /// The paragraph's position in the message.
    public var id: Int
    /// English, or Pinglish with the original punctuation.
    public var text: String
    /// Pinglish only: one reading for each Persian word, in order.
    public var readings: [Reading]?

    public init(id: Int, text: String, readings: [Reading]? = nil) {
        self.id = id
        self.text = text
        self.readings = readings
    }
}

/// How one written word sounds in its sentence.
public struct Reading: Hashable, Codable, Sendable {
    public var text: String
    public var isUnsure: Bool

    public init(text: String, isUnsure: Bool = false) {
        self.text = text
        self.isUnsure = isUnsure
    }
}
