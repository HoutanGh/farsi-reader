import ReaderCore
import SwiftUI

/// The start of the message being replied to.
struct ReplyQuote: View {
    let original: Message
    @Environment(\.persianTextSize) private var textSize

    var body: some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 1)
                .frame(width: 2)
            Text(original.text.isEmpty ? original.content.attachment ?? "" : original.text)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .environment(\.layoutDirection, original.hasPersian ? .rightToLeft : .leftToRight)
        .font(.system(size: textSize * 0.7))
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("In reply to: \(original.text)")
    }
}
