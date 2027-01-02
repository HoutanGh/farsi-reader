import ReaderCore
import SwiftUI

/// A chat's messages, oldest at the top, opening at the newest. Older ones load on scrolling up.
struct ChatView: View {
    let chat: ChatModel
    @AppStorage(Preferences.showsBots) private var showsBots = false
    @Environment(\.theme) private var theme

    @State private var isNearTop = false
    @State private var isNearBottom = true
    @State private var isFarUp = false
    /// Whether new messages stay in view as they arrive.
    @State private var isAtNewest = true
    @State private var position = ScrollPosition()
    @State private var slide = SteadyWidth.Slide()
    @State private var places = RowPlaces()
    /// Whether the chat has finished opening at its newest message.
    @State private var hasOpened = false

    var body: some View {
        content
            .navigationTitle(chat.chat.title)
            .toolbar(removing: .title)
            .toolbar {
                ToolbarItem(placement: .navigation) {
                    Text(theme.label(chat.chat.title, size: 16, weight: .semibold))
                        .foregroundStyle(theme.ink)
                        .lineLimit(1)
                        .fixedSize()
                        .padding(.horizontal, 6)
                }
                .sharedBackgroundVisibility(.hidden)
            }
            // Narrower than this, a column has no room for its buttons.
            .frame(minWidth: 600)
            .onChange(of: showsBots, initial: true) { chat.showsBots = showsBots }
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
                Column(places: places) {
                    ChatStart(chat: chat)
                    ForEach(rows) { row in
                        Column(alignment: .center) {
                            if row.startsDay { DayHeading(date: row.message.message.content.date) }
                            MessageView(message: row.message, showsAuthor: row.showsAuthor)
                        }
                        #if DEBUG
                        .onGeometryChange(for: Double.self) { $0.frame(in: .scrollView).minY } action: {
                            DebugSnapshot.places[row.id] = $0
                        }
                        #endif
                        .layoutValue(key: RowID.self, value: row.id)
                    }
                }
                .frame(maxWidth: 1160)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
                .modifier(SteadyWidth(slide: $slide))
            }
            .background {
                HStack(spacing: 0) {
                    theme.page
                    theme.facingPage
                }
                .steady(slide)
                // The two pages meet in the middle of the text, not of the window, which has a sidebar.
                .ignoresSafeArea(edges: .vertical)
            }
            .background(theme.page)
            .scrollEdgeEffectStyle(.soft, for: .top)
            .scrollPosition($position)
            .defaultScrollAnchor(.bottom, for: .initialOffset)
            // At the newest message, new ones stay in view. Elsewhere, opening help pushes down what's below it.
            .defaultScrollAnchor(isAtNewest ? .bottom : .top, for: .sizeChanges)
            .onScrollGeometryChange(for: ScrollPlace.self, of: ScrollPlace.init) { old, new in
                if hasOpened { scrolled(from: old, to: new) }
            }
            .onScrollGeometryChange(for: Bool.self) { $0.visibleRect.minY < 800 } action: { isNearTop = $1 }
            .onScrollGeometryChange(for: Bool.self) { $0.roomBelow < 800 } action: { isNearBottom = $1 }
            .onScrollGeometryChange(for: Bool.self) { $0.roomBelow > $0.containerSize.height * 2 } action: { isFarUp = $1 }
            .task {
                // The first layout starts at the top, which mustn't count as scrolling back.
                position.scrollTo(edge: .bottom)
                try? await Task.sleep(for: .milliseconds(400))
                hasOpened = true
            }
            .onChange(of: needsOlder, initial: true) {
                if needsOlder { Task { await chat.loadOlder() } }
            }
            .onChange(of: needsNewer) {
                if needsNewer { Task { await chat.loadNewer() } }
            }
            .overlay(alignment: .bottomTrailing) {
                if hasOpened, !isAtNewest, chat.hasNewer || isFarUp {
                    NewestButton(action: goToNewest)
                }
            }
            .safeAreaInset(edge: .bottom) {
                if let problem = chat.problem { SavedOnlyLabel(problem: problem) }
            }
        }
    }

    private var needsOlder: Bool {
        hasOpened && isNearTop && !isLoading && !chat.reachesStart && (chat.problem == nil || chat.hasOlderSaved)
    }

    private var needsNewer: Bool {
        hasOpened && isNearBottom && !isLoading && chat.hasNewer
    }

    private var isLoading: Bool { chat.isLoadingOlder || chat.isLoadingNewer || chat.isRefreshing }

    private func goToNewest() {
        isAtNewest = true
        position.scrollTo(edge: .bottom)
        Task { await chat.goToNewest() }
    }

    private func scrolled(from old: ScrollPlace, to new: ScrollPlace) {
        if new.height != old.height || new.window != old.window {
            // The messages changed, or the window did. Neither may move what's being read.
            if isAtNewest {
                position.scrollTo(edge: .bottom)
            } else if let place = places.newPlace(of: old.offset, oldHeight: old.height, newHeight: new.height),
                abs(place - new.offset) > 0.5
            {
                position.scrollTo(y: place)
            }
        } else if new.isAtBottom != isAtNewest, new.isAtBottom || new.offset < old.offset {
            // The reader scrolled. Only going up leaves the newest message, as this also hears of the
            // moves made above, and those can take more than one step.
            isAtNewest = chat.readerIs(atBottom: new.isAtBottom)
        }
    }

    private nonisolated struct ScrollPlace: Equatable {
        /// Positions are set from below the title bar, so its height is added.
        var offset: Double
        var height: Double
        var window: Double
        var isAtBottom: Bool

        init(_ geometry: ScrollGeometry) {
            offset = geometry.contentOffset.y + geometry.contentInsets.top
            height = geometry.contentSize.height
            window = geometry.containerSize.height
            isAtBottom = geometry.roomBelow < 40
        }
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

extension ScrollGeometry {
    /// How much there is below what's in view.
    fileprivate nonisolated var roomBelow: Double { contentSize.height - visibleRect.maxY }
}
