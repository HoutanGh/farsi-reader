import Foundation

/// One line of a message with something in it. Help is shown under each paragraph.
public struct Paragraph: Identifiable, Hashable, Sendable {
    public let id: Int
    public let text: String

    public var hasPersian: Bool { PersianText.hasPersian(text) }
    public var words: [String] { PersianText.words(in: text).map { String(text[$0]) } }

    public static func split(_ text: String) -> [Paragraph] {
        text.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .enumerated()
            .map { Paragraph(id: $0.offset, text: $0.element) }
    }
}
