import Foundation

/// Something learnt from a correction, such as "ریپ means reply". It's sent along whenever the
/// word appears again.
public struct WordNote: Identifiable, Hashable, Sendable {
    public let id: Int64
    public var word: String
    public var note: String
}
