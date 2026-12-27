import ReaderCore
import SwiftUI

/// Persian and English in one line, each in its own font. Left to itself, macOS would fill in the
/// Persian from whichever font it finds first.
extension Theme {
    /// For mostly English text, such as names and notes.
    func label(_ text: String, size: Double = 13, weight: Font.Weight = .regular) -> AttributedString {
        var result = AttributedString(text)
        result.font = font(size, weight: weight)
        for run in PersianText.persianRuns(in: text) {
            if let range = Range(run, in: result) { result[range].font = .system(size: size, weight: weight) }
        }
        return result
    }

    /// For Persian messages. The English is slightly smaller, to match the height of the Persian.
    func persian(_ text: String, size: Double) -> AttributedString {
        var result = AttributedString(text)
        result.font = .system(size: size)
        for match in text.matches(of: /[A-Za-z][A-Za-z0-9'’._\/-]*/) {
            if let range = Range(match.range, in: result) { result[range].font = font(size * 0.88) }
        }
        return result
    }
}
