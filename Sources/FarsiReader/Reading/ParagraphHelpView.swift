import ReaderCore
import SwiftUI

/// Whatever help is open for one paragraph.
struct ParagraphHelpView: View {
    let paragraph: Paragraph
    let message: MessageModel

    var body: some View {
        ForEach(HelpKind.allCases, id: \.self) { kind in
            let help = message[kind]
            if help.isShown, let text = help.paragraphs[paragraph.id] {
                HelpText(kind: kind, help: text, paragraph: paragraph)
            }
        }
    }
}
