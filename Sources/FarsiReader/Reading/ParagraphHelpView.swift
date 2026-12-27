import ReaderCore
import SwiftUI

/// The help for one paragraph: its buttons, and under them whatever is open.
struct ParagraphHelpView: View {
    let paragraph: ParagraphModel

    var body: some View {
        Column(spacing: 10) {
            HelpButtons(paragraph: paragraph)
            ForEach(HelpKind.allCases.filter { paragraph[$0].isShown }, id: \.self) { kind in
                let help = paragraph[kind]
                if let text = help.text {
                    HelpText(kind: kind, help: text, paragraph: paragraph.paragraph)
                }
                if let problem = help.problem {
                    ProblemLabel(problem: problem) { Task { await paragraph.show(kind) } }
                }
                CorrectionLabel(kind: kind, paragraph: paragraph)
            }
        }
    }
}
