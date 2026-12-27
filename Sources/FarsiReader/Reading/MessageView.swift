import ReaderCore
import SwiftUI

/// One message in Persian, with the Pinglish and English of each paragraph a click away.
struct MessageView: View {
    let message: MessageModel
    let showsAuthor: Bool
    @Environment(\.persianTextSize) private var textSize

    var body: some View {
        Column(spacing: textSize * 0.6) {
            if hasHeading {
                FacingRow {
                    MessageHeading(message: message, showsAuthor: showsAuthor)
                } help: {
                    EmptyView()
                }
            }
            ForEach(message.paragraphs) { paragraph in
                FacingRow {
                    PersianLine(paragraph: paragraph.paragraph)
                } help: {
                    if paragraph.paragraph.hasPersian { ParagraphHelpView(paragraph: paragraph) }
                }
            }
        }
        .padding(.top, textSize * spaceAbove)
        .padding(.bottom, textSize * 0.3)
        .contentShape(.rect)
        .contextMenu {
            if message.paragraphs.count(where: \.paragraph.hasPersian) > 1 {
                ForEach(HelpKind.allCases, id: \.self) { kind in
                    Button("\(message.isShowingAll(kind) ? "Hide" : "Show") All the \(kind.title)") {
                        Task { await message.toggleAll(kind) }
                    }
                }
                Divider()
            }
            Button("Copy Persian", action: copyText)
            Button("Copy Message Number (\(message.id))", action: copyNumber)
        }
    }

    /// Least between messages by the same person, and most between a channel's posts.
    private var spaceAbove: Double {
        message.message.content.authorID == nil ? 1.8 : showsAuthor ? 1 : 0.3
    }

    private var hasHeading: Bool {
        showsAuthor || message.original != nil || message.message.content.attachment != nil
    }

    private func copyText() { copy(message.message.text) }

    /// For asking about a message in a chat with Claude.
    private func copyNumber() { copy(String(message.id)) }

    private func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}
