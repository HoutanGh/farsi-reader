import ReaderCore
import SwiftUI

/// A paragraph as it was written: Persian from the right, anything else from the left.
struct PersianLine: View {
    let paragraph: Paragraph
    @Environment(\.persianTextSize) private var textSize
    @Environment(\.theme) private var theme

    var body: some View {
        let text = paragraph.text
        Text(
            paragraph.hasPersian
                ? theme.persian(text, size: textSize) : theme.label(text, size: textSize * 0.77)
        )
            .foregroundStyle(theme.ink)
            .lineSpacing(paragraph.hasPersian ? textSize * 0.32 : textSize * 0.15)
            .textSelection(.enabled)
            .environment(\.layoutDirection, paragraph.hasPersian ? .rightToLeft : .leftToRight)
    }
}
