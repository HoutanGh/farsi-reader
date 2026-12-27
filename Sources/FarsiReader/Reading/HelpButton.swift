import ReaderCore
import SwiftUI

/// Shows or hides the Pinglish or English of a message.
struct HelpButton: View {
    let kind: HelpKind
    let message: MessageModel

    var body: some View {
        let help = message[kind]
        Button(action: toggle) {
            HStack(spacing: 5) {
                Text(kind.title)
                if help.isWorking {
                    ProgressView()
                        .controlSize(.mini)
                }
            }
        }
        .buttonStyle(.bordered)
        .tint(help.isShown ? .accentColor : nil)
        .accessibilityLabel(help.isShown ? "Hide \(kind.title)" : "Show \(kind.title)")
        .accessibilityValue(help.isWorking ? "Translating" : "")
    }

    private func toggle() {
        Task { await message.toggle(kind) }
    }
}
