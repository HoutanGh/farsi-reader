import ReaderCore
import SwiftUI

/// Who wrote a message, and when, on the side the message starts from.
struct MessageHeading: View {
    let content: IncomingMessage
    private var isPersian: Bool { PersianText.hasPersian(content.text) }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            if let name = content.authorName {
                Text(name)
                    .fontWeight(.semibold)
                    .lineLimit(1)
            }
            Text(content.date, format: .dateTime.hour().minute())
                .foregroundStyle(.secondary)
        }
        .font(.callout)
        .frame(maxWidth: .infinity, alignment: .leading)
        .environment(\.layoutDirection, isPersian ? .rightToLeft : .leftToRight)
    }
}
