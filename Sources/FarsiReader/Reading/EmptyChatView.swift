import SwiftUI

/// Shown until a chat's first messages arrive.
struct EmptyChatView: View {
    let chat: ChatModel

    var body: some View {
        if let problem = chat.problem {
            ContentUnavailableView {
                Label("Messages couldn't be loaded", systemImage: "wifi.exclamationmark")
            } description: {
                Text(problem)
            } actions: {
                Button("Try Again", action: refresh)
            }
        } else if chat.isRefreshing {
            ProgressView("Loading messages…")
        } else {
            ContentUnavailableView("No messages yet", systemImage: "text.bubble")
        }
    }

    private func refresh() {
        Task { await chat.refresh() }
    }
}
