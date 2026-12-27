import SwiftUI

/// The top of a chat: older messages loading, or the very beginning.
struct ChatStart: View {
    let chat: ChatModel
    @Environment(\.theme) private var theme

    var body: some View {
        Group {
            if chat.reachesStart {
                Text("The beginning of this chat")
                    .foregroundStyle(theme.quietInk)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 5)
                    .background(theme.page, in: .capsule)
            } else {
                ProgressView()
                    .controlSize(.small)
                    .opacity(chat.isLoadingOlder ? 1 : 0)
                    .accessibilityHidden(!chat.isLoadingOlder)
            }
        }
        .font(theme.label)
        .frame(maxWidth: .infinity)
        .frame(height: 44)
    }
}
