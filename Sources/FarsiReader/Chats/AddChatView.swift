import ReaderCore
import SwiftUI
import TelegramSource

/// Picks a chat from the reader's own, or finds one from a link.
struct AddChatView: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var wantsComments = false
    @State private var joined: [Chat]?
    @State private var problem: String?
    @State private var isLooking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Add a Chat")
                .font(theme.title)
            TextField("Search your chats, or paste a Telegram link", text: $text)
                .textFieldStyle(.roundedBorder)
                .controlSize(.large)
                .onSubmit(openLink)
            if link != nil {
                Toggle("Open the group behind this channel's comments", isOn: $wantsComments)
            }
            if let problem {
                Label(problem, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
            }
            List(matches) { chat in
                Button {
                    add(chat)
                } label: {
                    Label {
                        Text(theme.label(chat.title))
                    } icon: {
                        Image(systemName: chat.kind == .channel ? "megaphone" : "bubble.left.and.bubble.right")
                    }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
            .overlay {
                if joined == nil {
                    if problem == nil { ProgressView("Loading your chats…") }
                } else if link == nil && matches.isEmpty {
                    ContentUnavailableView.search(text: text)
                }
            }
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Open Link", action: openLink)
                    .keyboardShortcut(.defaultAction)
                    .disabled(link == nil || isLooking)
            }
        }
        .padding(20)
        .frame(width: 460, height: 520)
        .task(loadChats)
    }

    /// Plain words search the list. Only something that looks like a link or @name is looked up.
    private var link: ChatLink? {
        let link = ChatLink(text: text, wantsComments: wantsComments)
        let looksLikeLink = link.text.hasPrefix("@") || link.text.contains("/")
        return looksLikeLink && link.target != nil ? link : nil
    }

    private var matches: [Chat] {
        let words = text.trimmingCharacters(in: .whitespaces)
        let chats = (joined ?? []).filter { chat in !model.chats.contains { $0.id == chat.id } }
        return words.isEmpty || link != nil ? chats : chats.filter { $0.title.localizedStandardContains(words) }
    }

    @Sendable private func loadChats() async {
        do { joined = try await model.session.joinedChats() } catch { problem = error.localizedDescription }
    }

    private func openLink() {
        guard let link, !isLooking else { return }
        isLooking = true
        problem = nil
        Task {
            do { add(try await model.session.find(link)) } catch { problem = error.localizedDescription }
            isLooking = false
        }
    }

    private func add(_ chat: Chat) {
        model.follow(chat)
        dismiss()
    }
}
