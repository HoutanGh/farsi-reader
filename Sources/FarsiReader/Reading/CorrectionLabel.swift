import ReaderCore
import SwiftUI

/// What a correction changed and why, with the other versions to go back to.
struct CorrectionLabel: View {
    let kind: HelpKind
    let paragraph: ParagraphModel
    @Environment(\.theme) private var theme

    var body: some View {
        let help = paragraph[kind]
        if help.versions.count > 1, let current = help.current {
            VStack(alignment: .leading, spacing: 4) {
                if let explanation = current.explanation {
                    Label {
                        Text(theme.label(explanation.readLeftToRight))
                    } icon: {
                        Image(systemName: "lightbulb")
                    }
                        .textSelection(.enabled)
                }
                Menu("\(kind.title) \(position(of: current)) of \(help.versions.count)") {
                    ForEach(help.versions) { version in
                        Button {
                            paragraph.use(version)
                        } label: {
                            Text("\(position(of: version)). \(version.maker.title)")
                            Text(version.text)
                            if version.id == current.id { Image(systemName: "checkmark") }
                        }
                    }
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }
            .font(theme.label)
            .foregroundStyle(theme.quietInk)
        }
    }

    private func position(of version: ReaderCore.Translation) -> Int {
        (paragraph[kind].versions.firstIndex { $0.id == version.id } ?? 0) + 1
    }
}

extension ReaderCore.Translation.Maker {
    var title: String {
        switch self {
        case .first: "First version"
        case .retry: "Tried again"
        case .chat: "Corrected in chat"
        }
    }
}
