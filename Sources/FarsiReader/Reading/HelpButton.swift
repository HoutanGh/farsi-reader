import ReaderCore
import SwiftUI

/// Shows or hides the Pinglish or English of a paragraph.
struct HelpButton: View {
    let kind: HelpKind
    let paragraph: ParagraphModel

    var body: some View {
        let help = paragraph[kind]
        Button(action: toggle) {
            HStack(spacing: 5) {
                Text(kind.title)
                if help.isWorking {
                    ProgressView()
                        .controlSize(.mini)
                }
            }
        }
        .buttonStyle(QuietButtonStyle(isOn: help.isShown))
        .accessibilityLabel(help.isShown ? "Hide \(kind.title)" : "Show \(kind.title)")
        .accessibilityValue(help.isWorking ? "Translating" : "")
    }

    private func toggle() {
        Task { await paragraph.toggle(kind) }
    }
}
