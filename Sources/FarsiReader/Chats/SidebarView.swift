import ReaderCore
import SwiftUI
import TelegramSource

/// The chats being followed.
struct SidebarView: View {
    @Environment(AppModel.self) private var model
    @State private var chatToRemove: Chat?

    var body: some View {
        @Bindable var model = model
        List(selection: $model.selection) {
            Section("Chats") {
                ForEach(model.chats) { chat in
                    Label(chat.title, systemImage: chat.kind == .channel ? "megaphone" : "bubble.left.and.bubble.right")
                        .contextMenu {
                            Button("Remove…", systemImage: "trash", role: .destructive) { chatToRemove = chat }
                        }
                }
            }
            if !model.requests.isEmpty {
                Section("Not Added Yet") {
                    ForEach(model.requests, content: ChatRequestRow.init)
                }
            }
        }
        .navigationSplitViewColumnWidth(min: 180, ideal: 230)
        .toolbar {
            Button("Add Chat", systemImage: "plus", action: AppModel.addChat)
                .help("Add a channel or group")
        }
        .safeAreaInset(edge: .bottom) { ConnectionLabel() }
        .sheet(isPresented: $model.isAddingChat) { AddChatView() }
        .confirmationDialog(
            "Remove \(chatToRemove?.title ?? "this chat")?", isPresented: $chatToRemove.isPresent, presenting: chatToRemove
        ) { chat in
            Button("Remove", role: .destructive) { model.unfollow(chat) }
        } message: { _ in
            Text("Its saved messages, translations and corrections will be deleted from this Mac. Nothing changes in Telegram.")
        }
    }
}

extension Optional {
    /// For dialogs that show while there's something to ask about.
    fileprivate var isPresent: Bool {
        get { self != nil }
        set { if !newValue { self = nil } }
    }
}
