import ReaderCore
import SwiftUI

/// A paragraph as it was written: Persian from the right, anything else from the left.
struct PersianLine: View {
    let paragraph: Paragraph
    @Environment(\.persianTextSize) private var textSize

    var body: some View {
        Text(paragraph.text)
            .font(.system(size: paragraph.hasPersian ? textSize : textSize * 0.75))
            .lineSpacing(textSize * 0.3)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
            .environment(\.layoutDirection, paragraph.hasPersian ? .rightToLeft : .leftToRight)
    }
}
