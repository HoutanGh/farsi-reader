import SwiftUI

/// The top of a chat: older messages loading, or the very beginning.
struct ChatStart: View {
    let chat: ChatModel

    var body: some View {
        Group {
            if chat.reachesStart {
                Text("The beginning of this chat")
                    .foregroundStyle(.secondary)
            } else {
                ProgressView()
                    .controlSize(.small)
                    .opacity(chat.isLoadingOlder ? 1 : 0)
                    .accessibilityHidden(!chat.isLoadingOlder)
            }
        }
        .font(.callout)
        .frame(maxWidth: .infinity)
        .frame(height: 44)
    }
}
