import ReaderCore
import SwiftUI

/// The start of the message being replied to.
struct ReplyQuote: View {
    let original: Message
    @Environment(\.persianTextSize) private var textSize
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 1)
                .fill(theme.accent)
                .frame(width: 2)
            Text(original.text.isEmpty ? theme.label(original.content.attachment ?? "") : quote)
                .lineLimit(1)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("In reply to: \(original.text)")
    }

    private var quote: AttributedString {
        original.hasPersian
            ? theme.persian(original.text, size: textSize * 0.7) : theme.label(original.text, size: textSize * 0.65)
    }
}
