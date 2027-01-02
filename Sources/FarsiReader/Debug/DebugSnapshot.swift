#if DEBUG
import AppKit
import ReaderCore
import SwiftUI
import TelegramSource

/// For checking the look and scrolling without screen recording. A debug build launched with
/// FARSI_SNAPSHOT set to a folder saves its window there as a PNG and quits.
/// FARSI_CHAT picks a chat by position, FARSI_THEME a theme by name and FARSI_SIZE the window's size
/// ("1200x800"). FARSI_HELP opens help on messages counted from the end, whole or by paragraph
/// ("1:english,3.0:pinglish"), FARSI_SCROLL scrolls to the top that many times, printing whether the
/// text on screen stayed put, FARSI_APP_ID ("number:hash") enters an app ID on the first login
/// screen and FARSI_CHANGE_ID goes back to it at the end, FARSI_ADD opens the Add Chat window, FARSI_SETTINGS the Settings window,
/// FARSI_RETRY ("1:english:what looks wrong") tries again on the first paragraph of one,
/// FARSI_DOWN then scrolls down that many times in the same way, FARSI_EDGE sets how near to the end they go, FARSI_NEWEST clicks the Newest button,
/// FARSI_WATCH prints what's loaded every second for that many seconds,
/// FARSI_HIDE hides the sidebar partway up a chat and prints whether the text on screen stayed put,
/// FARSI_SWITCH ("anar:dark") changes the settings while running,
/// FARSI_LAG prints how smoothly the sidebar, the window's size, help and changing chat respond,
/// FARSI_TRY_AGAIN shows the Try Again box for a message, counted from the end,
/// FARSI_TEXT_SIZE sets the size of the Persian, FARSI_APPEARANCE is "light" or "dark", and
/// FARSI_DELAY sets the seconds to wait before the picture. With FARSI_LAG, FARSI_REPEAT sets how many times the
/// sidebar slides and FARSI_SLIDES a folder for pictures taken partway.
enum DebugSnapshot {
    /// How far each message is from the top of the window.
    static var places: [Message.ID: Double] = [:]

    static func runIfAsked() {
        let environment = ProcessInfo.processInfo.environment
        guard let folder = environment["FARSI_SNAPSHOT"] else { return }
        NSApp.activate()
        Task { await watchForPauses() }
        Task {
            try? await Task.sleep(for: .seconds(1))
            let size = (environment["FARSI_SIZE"] ?? "").split(separator: "x").compactMap { Double($0) }
            if size.count == 2 { NSApp.windows.first?.setContentSize(NSSize(width: size[0], height: size[1])) }
            if let model = AppModel.current {
                if environment["FARSI_ADD"] != nil { model.isAddingChat = true }
                if environment["FARSI_SETTINGS"] != nil {
                    // As the menu does, since only a view can open the Settings window directly.
                    let menu = NSApp.mainMenu?.items.first?.submenu
                    if let index = menu?.items.firstIndex(where: { $0.title.hasPrefix("Settings") }) {
                        menu?.performActionForItem(at: index)
                    }
                }
                if let parts = environment["FARSI_APP_ID"]?.split(separator: ":").map(String.init), parts.count == 2,
                    let appID = TelegramAppID(id: parts[0], hash: parts[1])
                {
                    print("Before:", model.session.step)
                    try? model.session.submit(appID: appID)
                }
                if let position = environment["FARSI_CHAT"].flatMap(Int.init), model.chats.indices.contains(position) {
                    model.selection = model.chats[position].id
                    // Otherwise the last chat's messages are taken for this one's.
                    places = [:]
                }
                try? await Task.sleep(for: .seconds(1.5))
                for _ in 0..<(environment["FARSI_SCROLL"].flatMap(Int.init) ?? 0) { await scroll(up: true) }
                for item in (environment["FARSI_HELP"] ?? "").split(separator: ",") {
                    let parts = item.split(separator: ":")
                    guard parts.count == 2, let kind = HelpKind(rawValue: String(parts[1])) else { continue }
                    let place = parts[0].split(separator: ".").compactMap { Int($0) }
                    guard let message = message(fromEnd: place.first) else { continue }
                    if place.count == 2, message.paragraphs.indices.contains(place[1]) {
                        Task { await message.paragraphs[place[1]].toggle(kind) }
                    } else {
                        Task { await message.toggleAll(kind) }
                    }
                }
                let retry = (environment["FARSI_RETRY"] ?? "").split(separator: ":", maxSplits: 2).map(String.init)
                if retry.count == 3, let kind = HelpKind(rawValue: retry[1]),
                    let paragraph = message(fromEnd: Int(retry[0]))?.paragraphs.first
                {
                    while paragraph[kind].current == nil, paragraph[kind].problem == nil {
                        try? await Task.sleep(for: .milliseconds(100))
                    }
                    await paragraph.tryAgain(kind, note: retry[2])
                }
                for _ in 0..<(environment["FARSI_WATCH"].flatMap(Int.init) ?? 0) {
                    printState("")
                    try? await Task.sleep(for: .seconds(1))
                }
                for _ in 0..<(environment["FARSI_DOWN"].flatMap(Int.init) ?? 0) { await scroll(up: false) }
                if environment["FARSI_NEWEST"] != nil { await clickNewest() }
                if environment["FARSI_HIDE"] != nil { await hideSidebar() }
                if let parts = environment["FARSI_SWITCH"]?.split(separator: ":").map(String.init), parts.count == 2 {
                    UserDefaults.standard.set(parts[0], forKey: Preferences.theme)
                    UserDefaults.standard.set(parts[1], forKey: Preferences.brightness)
                }
                if environment["FARSI_LAG"] != nil { await measureLag(in: model) }
                if let paragraph = message(fromEnd: environment["FARSI_TRY_AGAIN"].flatMap(Int.init))?.paragraphs.first {
                    let theme = Theme.named(environment["FARSI_THEME"] ?? "")
                    let box = TryAgainView(paragraph: paragraph, kinds: HelpKind.allCases)
                        .environment(\.theme, theme).font(theme.label).tint(theme.accent)
                    NSWindow(contentViewController: NSHostingController(rootView: box)).orderFront(nil)
                }
            }
            try? await Task.sleep(for: .seconds(environment["FARSI_DELAY"].flatMap(Double.init) ?? 1))
            for (index, window) in NSApp.windows.enumerated() where window.isVisible {
                guard let number = UInt32(exactly: window.windowNumber), number > 0, let image = capture(number) else { continue }
                try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?
                    .write(to: URL(filePath: folder).appending(path: "\(index).png"))
            }
            if let session = AppModel.current?.session {
                if environment["FARSI_CHANGE_ID"] != nil {
                    try? await session.changeAppID()
                    try? await Task.sleep(for: .seconds(1))
                    print("After Change App ID:", session.step)
                }
                print("Telegram:", session.step, session.isOnline ? "online" : "offline")
                let start = ContinuousClock.now
                await session.close()
                print("Closed in", (ContinuousClock.now - start).formatted(.units(allowed: [.milliseconds])))
            }
            exit(0)
        }
    }

    private static func message(fromEnd position: Int?) -> MessageModel? {
        guard let messages = AppModel.current?.openChat?.messages, let position, messages.count >= position else { return nil }
        return messages[messages.count - position]
    }

    private static var scroller: NSScrollView? {
        NSApp.windows.compactMap(\.contentView).flatMap(scrollViews).max { $0.frame.width < $1.frame.width }
    }

    private static func printState(_ name: String) {
        guard let chat = AppModel.current?.openChat, let scroller else { return print("No chat") }
        let numbers = chat.messages.map(\.message.content.number)
        let below = (scroller.documentView?.frame.height ?? 0) - scroller.contentView.bounds.maxY
        print(
            "\(name) \(numbers.count) messages, \(numbers.first ?? 0) to \(numbers.last ?? 0);", "\(Int(below)) below;",
            chat.hasNewer ? "more newer;" : "", "longest pause \(longestPause.formatted(.units(allowed: [.milliseconds])))")
        longestPause = .zero
    }

    /// Scrolls to where the next page starts loading, a little before the end as a reader would be, and
    /// prints whether the message on screen stayed put.
    private static func scroll(up: Bool) async {
        guard let chat = AppModel.current?.openChat, let scroller else { return print("No scroll view found") }
        let height = scroller.documentView?.frame.height ?? 0
        let bottom = height - scroller.contentView.bounds.height
        let edge = ProcessInfo.processInfo.environment["FARSI_EDGE"].flatMap(Double.init) ?? 500
        scroller.contentView.scroll(to: NSPoint(x: 0, y: up ? min(edge, bottom) : max(bottom - edge, 0)))
        scroller.reflectScrolledClipView(scroller.contentView)
        try? await Task.sleep(for: .milliseconds(200))
        // Messages that were let go keep their last place here.
        let loaded = Set(chat.messages.map(\.id))
        places = places.filter { loaded.contains($0.key) }
        // The first message to start on screen, which should still be in the same place afterwards.
        guard let (watched, place) = places.filter({ $0.value >= 0 }).min(by: { $0.value < $1.value }) else {
            return print("No message on screen")
        }
        try? await Task.sleep(for: .seconds(1.2))
        let isLoaded = chat.messages.contains { $0.id == watched }
        printState(
            "\(up ? "Up:  " : "Down:") moved \(isLoaded ? places[watched].map { String(Int($0 - place)) } ?? "?" : "off screen");")
    }

    private static func clickNewest() async {
        guard let window = NSApp.windows.first(where: \.isVisible) else { return }
        printState("Before Newest:")
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = NSEvent.mouseEvent(
                with: type, location: NSPoint(x: window.frame.width - 65, y: 34), modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
                eventNumber: 0, clickCount: 1, pressure: 1)
            if let event { NSApp.postEvent(event, atStart: false) }
            try? await Task.sleep(for: .milliseconds(60))
        }
        try? await Task.sleep(for: .seconds(1.2))
        printState("After Newest: ")
    }

    private static var sidebar: NSSplitViewController? {
        func views(in view: NSView) -> [NSView] { [view] + view.subviews.flatMap(views) }
        return NSApp.windows.compactMap(\.contentView).flatMap(views).lazy.compactMap { $0 as? NSSplitView }.first?
            .delegate as? NSSplitViewController
    }

    /// Hides the sidebar in the middle of a chat, and prints how far the text on screen moved.
    private static func hideSidebar() async {
        guard let scroller = NSApp.windows.compactMap(\.contentView).lazy.flatMap(scrollViews).max(by: {
            $0.frame.width < $1.frame.width
        }) else { return }
        scroller.contentView.scroll(to: NSPoint(x: 0, y: (scroller.documentView?.frame.height ?? 0) * 0.6))
        scroller.reflectScrolledClipView(scroller.contentView)
        for _ in 0..<2 {
            try? await Task.sleep(for: .milliseconds(400))
            guard let (watched, place) = places.filter({ $0.value >= 0 }).min(by: { $0.value < $1.value }) else { return }
            sidebar?.toggleSidebar(nil)
            try? await Task.sleep(for: .milliseconds(900))
            print("At \(Int(scroller.contentView.bounds.minY)) of \(Int(scroller.documentView?.frame.height ?? 0)):", places.count, "rows;",
                "Sidebar \(sidebar?.splitViewItems[0].isCollapsed == true ? "hidden" : "shown"); message \(watched) moved from",
                "\(Int(place)) to \(places[watched].map { String(Int($0)) } ?? "off screen")")
        }
        sidebar?.toggleSidebar(nil)
        try? await Task.sleep(for: .milliseconds(900))
    }

    private static func measureLag(in model: AppModel) async {
        guard let window = NSApp.windows.first(where: \.isVisible) else { return print("No window") }
        print("Messages:", model.openChat?.messages.count ?? 0)
        guard let sidebar else { return print("No sidebar") }
        var slides = 0
        func toggleSidebar() {
            sidebar.toggleSidebar(nil)
            slides += 1
            guard let folder = ProcessInfo.processInfo.environment["FARSI_SLIDES"], slides <= 2 else { return }
            let file = URL(filePath: folder).appending(path: "slide\(slides).png")
            Task {
                try? await Task.sleep(for: .milliseconds(110))
                guard let image = capture(UInt32(window.windowNumber)) else { return }
                try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: file)
            }
        }
        for _ in 0..<(ProcessInfo.processInfo.environment["FARSI_REPEAT"].flatMap(Int.init) ?? 2) {
            await measure("Hide sidebar") { toggleSidebar() }
            await measure("Show sidebar") { toggleSidebar() }
        }
        if ProcessInfo.processInfo.environment["FARSI_LAG"] == "sidebar" { return }
        await measure("Move pointer") {
            let height = window.contentView?.bounds.height ?? 0
            for step in 0..<40 {
                let place = NSPoint(x: window.frame.width * 0.75, y: height * (0.1 + 0.02 * Double(step)))
                if let event = NSEvent.mouseEvent(
                    with: .mouseMoved, location: place, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: window.windowNumber, context: nil, eventNumber: step, clickCount: 0, pressure: 0)
                { NSApp.postEvent(event, atStart: false) }
                try? await Task.sleep(for: .milliseconds(16))
            }
        }
        await measure("Resize window") {
            let frame = window.frame
            for step in 1...20 {
                window.setContentSize(NSSize(width: frame.width - Double(step) * 8, height: frame.height))
                try? await Task.sleep(for: .milliseconds(16))
            }
            window.setFrame(frame, display: true)
        }
        if let paragraph = message(fromEnd: 2)?.paragraphs.first {
            await measure("Open help") { paragraph[.english].isShown = true; paragraph[.english].problem = "Made-up problem" }
            await measure("Close help") { paragraph[.english].isShown = false }
        }
        if let current = model.selection, let other = model.chats.first(where: { $0.id != current }) {
            await measure("Change chat") { model.selection = other.id }
            await measure("Change back") { model.selection = current }
        }
        await measure("Doing nothing") {}
    }

    /// Prints the pauses longer than two frames while something happens, and for a second after.
    private static func measure(_ name: String, _ action: () async -> Void) async {
        pauses = []
        pauseTimes = []
        let began = ContinuousClock.now
        await action()
        try? await Task.sleep(for: .seconds(1))
        let long = pauses.filter { $0 > .milliseconds(34) }
        func milliseconds(_ duration: Duration) -> Int { Int(duration / .milliseconds(1)) }
        let hidden = sidebar?.splitViewItems[0].isCollapsed == true
        print(hidden ? "[hidden]" : "[shown]", AppModel.current?.openChat?.messages.count ?? 0, "\(name): longest \(milliseconds(pauses.max() ?? .zero)) ms, \(long.count) long, \(milliseconds(long.reduce(.zero, +))) ms in all;", zip(pauseTimes, pauses).filter { $0.1 > .milliseconds(20) }.map { "\(milliseconds($0.1))@\(milliseconds($0.0 - began))" }.joined(separator: " "))
    }

    private static var pauses: [Duration] = []
    private static var pauseTimes: [ContinuousClock.Instant] = []

    /// The longest the app has been too busy to respond.
    private static var longestPause = Duration.zero

    private static func watchForPauses() async {
        let clock = ContinuousClock()
        while !Task.isCancelled {
            let start = clock.now
            try? await Task.sleep(for: .milliseconds(5))
            longestPause = max(longestPause, clock.now - start)
            pauses.append(clock.now - start)
            pauseTimes.append(start)
        }
    }

    private static func scrollViews(in view: NSView) -> [NSScrollView] {
        ((view as? NSScrollView).map { [$0] } ?? []) + view.subviews.flatMap(scrollViews)
    }

    /// The window as the window server draws it. The function has gone from the SDK but not the
    /// system, and an app may capture its own windows without asking.
    private static func capture(_ number: UInt32) -> CGImage? {
        typealias CreateImage = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
        guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImage") else { return nil }
        let create = unsafeBitCast(symbol, to: CreateImage.self)
        return create(.null, 1 << 3, number, 1 << 0 | 1 << 3)?.takeRetainedValue()
    }
}
#endif
