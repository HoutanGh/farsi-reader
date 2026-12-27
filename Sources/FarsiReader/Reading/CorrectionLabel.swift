import ReaderCore
import SwiftUI

/// What a correction changed and why, with the other versions to go back to.
struct CorrectionLabel: View {
    let kind: HelpKind
    let message: MessageModel

    var body: some View {
        let help = message[kind]
        if help.versions.count > 1, let current = help.current {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if let explanation = current.explanation {
                    Label(explanation.readLeftToRight, systemImage: "lightbulb")
                        .textSelection(.enabled)
                }
                Menu("\(kind.title) \(position(of: current)) of \(help.versions.count)") {
                    ForEach(help.versions) { version in
                        Button {
                            message.use(version)
                        } label: {
                            Text("\(position(of: version)). \(version.maker.title)")
                            Text(version.paragraphs.first?.text ?? "")
                            if version.id == current.id { Image(systemName: "checkmark") }
                        }
                    }
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }
            .font(.callout)
            .foregroundStyle(.secondary)
        }
    }

    private func position(of version: ReaderCore.Translation) -> Int {
        (message[kind].versions.firstIndex { $0.id == version.id } ?? 0) + 1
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
