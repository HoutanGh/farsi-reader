import ReaderCore
import SwiftUI

/// One message in Persian, with its Pinglish and English a click away.
struct MessageView: View {
    let message: MessageModel
    let showsAuthor: Bool
    @Environment(\.persianTextSize) private var textSize

    var body: some View {
        let content = message.message.content
        let paragraphs = message.paragraphs
        VStack(alignment: .leading, spacing: 6) {
            if showsAuthor { MessageHeading(content: content) }
            if let original = message.original { ReplyQuote(original: original) }
            if let attachment = content.attachment {
                Label(attachment, systemImage: "paperclip")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            // A short message shares its line with the buttons. Longer ones have them underneath.
            if paragraphs.count == 1, let paragraph = paragraphs.first, paragraph.hasPersian {
                SharedLineLayout {
                    HelpButtons(message: message)
                    PersianLine(paragraph: paragraph)
                }
                ParagraphHelpView(paragraph: paragraph, message: message)
            } else {
                VStack(alignment: .leading, spacing: textSize * 0.55) {
                    ForEach(paragraphs) { paragraph in
                        VStack(alignment: .leading, spacing: 6) {
                            PersianLine(paragraph: paragraph)
                            ParagraphHelpView(paragraph: paragraph, message: message)
                        }
                    }
                }
                if message.message.hasPersian { HelpButtons(message: message) }
            }
            HelpNotes(message: message)
        }
        .padding(.top, showsAuthor ? 16 : 6)
        .padding(.bottom, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contextMenu {
            Button("Copy Persian", action: copyText)
            Button("Copy Message Number (\(message.id))", action: copyNumber)
        }
    }

    private func copyText() { copy(message.message.text) }

    /// For asking about a message in a chat with Claude.
    private func copyNumber() { copy(String(message.id)) }

    private func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}
