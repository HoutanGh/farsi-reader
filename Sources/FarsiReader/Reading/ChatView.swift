import ReaderCore
import SwiftUI

/// A chat's messages, oldest at the top, opening at the newest. Older ones load on scrolling up.
struct ChatView: View {
    let chat: ChatModel
    @AppStorage(Preferences.showsBots) private var showsBots = false

    @State private var isNearTop = false
    @State private var isAtBottom = true
    @State private var position = ScrollPosition()
    /// Whether the chat has finished opening at its newest message.
    @State private var hasOpened = false

    var body: some View {
        content
            .navigationTitle(chat.chat.title)
            .task { await chat.refresh() }
    }

    @ViewBuilder private var content: some View {
        if chat.messages.isEmpty {
            EmptyChatView(chat: chat)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                // Not lazy: a lazy stack guesses the heights of messages it hasn't drawn, so the text jumps
                // when older ones load above it.
                VStack(alignment: .leading, spacing: 0) {
                    ChatStart(chat: chat)
                    ForEach(rows) { row in
                        VStack(spacing: 0) {
                            if row.startsDay { DayHeading(date: row.message.message.content.date) }
                            MessageView(message: row.message, showsAuthor: row.showsAuthor)
                        }
                        #if DEBUG
                        .onGeometryChange(for: Double.self) { $0.frame(in: .scrollView).minY } action: {
                            DebugSnapshot.places[row.id] = $0
                        }
                        #endif
                    }
                }
                .frame(maxWidth: 720)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
            .scrollPosition($position)
            .defaultScrollAnchor(.bottom, for: .initialOffset)
            // At the bottom, new messages stay in view. Elsewhere, opening help pushes down what's below it.
            .defaultScrollAnchor(isAtBottom ? .bottom : .top, for: .sizeChanges)
            .onScrollGeometryChange(for: ScrollPlace.self) {
                // Positions are set from below the title bar, so its height is added.
                ScrollPlace(offset: $0.contentOffset.y + $0.contentInsets.top, height: $0.contentSize.height)
            } action: { old, new in
                // Older messages arriving above mustn't move what's being read.
                if hasOpened, chat.isLoadingOlder, new.height > old.height {
                    position.scrollTo(y: old.offset + new.height - old.height)
                }
            }
            .onScrollGeometryChange(for: Bool.self) { $0.visibleRect.minY < 800 } action: { isNearTop = $1 }
            .onScrollGeometryChange(for: Bool.self) {
                $0.visibleRect.maxY > $0.contentSize.height - 40
            } action: {
                isAtBottom = $1
            }
            .task {
                // The first layout starts at the top, which mustn't count as scrolling back.
                position.scrollTo(edge: .bottom)
                try? await Task.sleep(for: .milliseconds(400))
                hasOpened = true
            }
            .onChange(of: needsOlder, initial: true) {
                if needsOlder { Task { await chat.loadOlder(showingBots: showsBots) } }
            }
            .safeAreaInset(edge: .bottom) {
                if let problem = chat.problem { SavedOnlyLabel(problem: problem) }
            }
        }
    }

    private var needsOlder: Bool {
        hasOpened && isNearTop && !chat.isLoadingOlder && !chat.isRefreshing && !chat.reachesStart && chat.problem == nil
    }

    private nonisolated struct ScrollPlace: Equatable {
        var offset: Double
        var height: Double
    }

    private struct Row: Identifiable {
        let message: MessageModel
        let startsDay: Bool
        let showsAuthor: Bool
        var id: Message.ID { message.id }
    }

    private var rows: [Row] {
        var previous: IncomingMessage?
        return chat.messages.filter { showsBots || !$0.message.content.isBot }.map { message in
            let content = message.message.content
            defer { previous = content }
            let startsDay = previous.map { !Calendar.current.isDate($0.date, inSameDayAs: content.date) } ?? true
            return Row(
                message: message, startsDay: startsDay,
                showsAuthor: startsDay || content.authorID == nil || previous?.authorID != content.authorID)
        }
    }
}
