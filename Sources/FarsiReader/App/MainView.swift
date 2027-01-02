import SwiftUI
import TelegramSource

struct MainView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        content
            .task { await model.watchForOutsideChanges() }
            .task(id: model.session.step) {
                if model.session.step == .signedIn { await model.signedIn() }
            }
            .onChange(of: model.session.isOnline) {
                // Telegram doesn't pass on everything that was sent while the Mac was asleep or offline.
                if model.session.isOnline { model.catchUp() }
            }
            .alert("Something went wrong", isPresented: $model.hasProblem) {
            } message: {
                Text(model.problem ?? "")
            }
    }

    @ViewBuilder private var content: some View {
        // Saved chats can be read while connecting, or without a connection at all.
        if needsSigningIn {
            LoginView()
        } else {
            NavigationSplitView {
                SidebarView()
            } detail: {
                if let chat = model.openChat {
                    ChatView(chat: chat)
                        .id(chat.chat.id)
                } else {
                    NoChatView()
                }
            }
        }
    }

    private var needsSigningIn: Bool {
        #if DEBUG
        if DemoSource.isOn { return false }
        #endif
        return switch model.session.step {
        case .signedIn: false
        case .connecting: model.chats.isEmpty
        default: true
        }
    }
}
