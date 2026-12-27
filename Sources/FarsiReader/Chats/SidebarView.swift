import ReaderCore
import SwiftUI
import TelegramSource

/// The chats being followed.
struct SidebarView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    @State private var chatToRemove: Chat?

    var body: some View {
        @Bindable var model = model
        List(selection: $model.selection) {
            Section {
                ForEach(model.chats) { chat in
                    Label {
                        Text(theme.label(chat.title, size: 14))
                    } icon: {
                        Image(systemName: chat.kind == .channel ? "megaphone" : "bubble.left.and.bubble.right")
                    }
                        .contextMenu {
                            Button("Remove…", systemImage: "trash", role: .destructive) { chatToRemove = chat }
                        }
                }
            } header: {
                HStack {
                    header("Chats")
                    Spacer()
                    Button(action: AppModel.addChat) {
                        Label("Add Chat", systemImage: "plus")
                            .labelStyle(.iconOnly)
                            .frame(width: 24, height: 24)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.borderless)
                    .help("Add a channel or group")
                }
            }
            if !model.requests.isEmpty {
                Section {
                    ForEach(model.requests, content: ChatRequestRow.init)
                } header: {
                    header("Not Added Yet")
                }
            }
        }
        .navigationSplitViewColumnWidth(min: 180, ideal: 230)
        .safeAreaInset(edge: .bottom) {
            HStack {
                SettingsLink {
                    Label("Settings", systemImage: "gearshape")
                        .labelStyle(.iconOnly)
                        .frame(width: 28, height: 28)
                        .contentShape(.rect)
                }
                .buttonStyle(.borderless)
                .help("Settings")
                ConnectionLabel()
                Spacer(minLength: 0)
            }
            .padding(8)
        }
        .sheet(isPresented: $model.isAddingChat) { AddChatView() }
        .confirmationDialog(
            "Remove \(chatToRemove?.title ?? "this chat")?", isPresented: $chatToRemove.isPresent, presenting: chatToRemove
        ) { chat in
            Button("Remove", role: .destructive) { model.unfollow(chat) }
        } message: { _ in
            Text("Its saved messages, translations and corrections will be deleted from this Mac. Nothing changes in Telegram.")
        }
    }

    private func header(_ title: String) -> some View {
        Text(title).font(theme.font(11.5, weight: .semibold))
    }
}

extension Optional {
    /// For dialogs that show while there's something to ask about.
    fileprivate var isPresent: Bool {
        get { self != nil }
        set { if !newValue { self = nil } }
    }
}
