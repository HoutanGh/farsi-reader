import SwiftUI

struct NoChatView: View {
    var body: some View {
        ContentUnavailableView {
            Label("No chat open", systemImage: "text.bubble")
        } description: {
            Text("Add a Telegram channel or group to start reading.")
        } actions: {
            Button("Add Chat…", action: AppModel.addChat)
                .buttonStyle(.borderedProminent)
        }
    }
}
