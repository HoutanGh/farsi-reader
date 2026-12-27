import ReaderCore
import SwiftUI

/// The Pinglish and English buttons, and Try Again once something is showing.
struct HelpButtons: View {
    let message: MessageModel
    @State private var isTryingAgain = false

    var body: some View {
        let doubtable = HelpKind.allCases.filter { message[$0].isShown && message[$0].current != nil }
        HStack(spacing: 8) {
            ForEach(HelpKind.allCases, id: \.self) { kind in
                HelpButton(kind: kind, message: message)
            }
            if !doubtable.isEmpty {
                Button("Try Again…", action: startTryingAgain)
                    .buttonStyle(.borderless)
                    .help("Tell Claude something looks wrong")
                    .popover(isPresented: $isTryingAgain, arrowEdge: .bottom) {
                        TryAgainView(message: message, kinds: doubtable)
                    }
            }
        }
        .controlSize(.small)
        .fixedSize()
    }

    private func startTryingAgain() { isTryingAgain = true }
}
