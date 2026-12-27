import ReaderCore
import SwiftUI

/// What stands above a message: who wrote it and when, what it replies to and what came with it.
struct MessageHeading: View {
    let message: MessageModel
    let showsAuthor: Bool
    @Environment(\.theme) private var theme

    var body: some View {
        let content = message.message.content
        VStack(alignment: .leading, spacing: 6) {
            if showsAuthor {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    if let name = content.authorName {
                        Text(theme.label(name, weight: .semibold))
                            .foregroundStyle(theme.ink)
                            .lineLimit(1)
                    }
                    Text(content.date, format: .dateTime.hour().minute())
                }
            }
            if let original = message.original { ReplyQuote(original: original) }
            if let attachment = content.attachment {
                Label(attachment, systemImage: "paperclip")
            }
        }
        .font(theme.label)
        .foregroundStyle(theme.quietInk)
        .frame(maxWidth: .infinity, alignment: .leading)
        // Starts from the middle of the window, as the Persian does.
        .environment(\.layoutDirection, .rightToLeft)
    }
}
