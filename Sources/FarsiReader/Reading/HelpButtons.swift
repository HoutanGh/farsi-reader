import ReaderCore
import SwiftUI

/// The Pinglish and English buttons, and Try Again once something is showing.
struct HelpButtons: View {
    let paragraph: ParagraphModel
    @State private var isTryingAgain = false

    var body: some View {
        let doubtable = HelpKind.allCases.filter { paragraph[$0].isShown && paragraph[$0].current != nil }
        HStack(spacing: 8) {
            ForEach(HelpKind.allCases, id: \.self) { kind in
                HelpButton(kind: kind, paragraph: paragraph)
            }
            if !doubtable.isEmpty {
                Button("Try Again…", action: startTryingAgain)
                    .buttonStyle(QuietButtonStyle(isOn: false, hasFill: false))
                    .help("Tell Claude something looks wrong")
                    .popover(isPresented: $isTryingAgain, arrowEdge: .bottom) {
                        TryAgainView(paragraph: paragraph, kinds: doubtable)
                    }
            }
        }
        .fixedSize()
    }

    private func startTryingAgain() { isTryingAgain = true }
}
