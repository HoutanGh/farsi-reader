import ReaderCore
import SwiftUI

/// The Pinglish or English of one paragraph. Pinglish is in italics, as books set transliteration. Readings Claude isn't sure of have a dotted underline.
struct HelpText: View {
    let kind: HelpKind
    let help: ParagraphHelp
    let paragraph: Paragraph
    @Environment(\.persianTextSize) private var textSize
    @Environment(\.theme) private var theme

    var body: some View {
        Text(styled)
            .font(theme.font(textSize * 0.77))
            .italic(kind == .pinglish)
            .foregroundStyle(kind == .pinglish ? theme.accent : theme.ink)
            .lineSpacing(textSize * 0.18)
            .textSelection(.enabled)
            .accessibilityLabel("\(kind.title): \(help.text)")
            .help(isUnsure ? "Claude isn't sure how the underlined words are said" : "")
    }

    private var isUnsure: Bool { help.readings?.contains(where: \.isUnsure) ?? false }

    private var styled: AttributedString {
        guard isUnsure, let readings = help.readings else { return AttributedString(help.text.readLeftToRight) }
        return PersianText.pieces(of: paragraph.text, with: readings).reduce(into: AttributedString()) { result, piece in
            var text = AttributedString(piece.text)
            if piece.isUnsure { text.underlineStyle = Text.LineStyle(pattern: .dot) }
            result += text
        }
    }
}

extension HelpKind {
    var title: String {
        switch self {
        case .pinglish: "Pinglish"
        case .english: "English"
        }
    }
}

extension String {
    /// English that starts with a Persian word would otherwise be laid out from the right.
    var readLeftToRight: String { "\u{200e}\(self)" }
}
