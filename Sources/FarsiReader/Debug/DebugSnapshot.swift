#if DEBUG
import AppKit
import ReaderCore
import TelegramSource

/// For checking the look and scrolling without screen recording. A debug build launched with
/// FARSI_SNAPSHOT set to a folder saves its window there as a PNG and quits.
/// FARSI_CHAT picks a chat by position, FARSI_HELP opens help on messages counted from the end
/// ("1:english,3:pinglish"), FARSI_SCROLL scrolls to the top that many times, printing whether the
/// text on screen stayed put, FARSI_APP_ID ("number:hash") enters an app ID on the first login
/// screen and FARSI_CHANGE_ID goes back to it at the end, FARSI_ADD opens the Add Chat window,
/// FARSI_RETRY ("1:english:what looks wrong") tries again on a message with help open,
/// FARSI_APPEARANCE is "light" or "dark", and FARSI_DELAY sets the seconds to wait before the picture.
enum DebugSnapshot {
    /// How far each message is from the top of the window.
    static var places: [Message.ID: Double] = [:]

    static func runIfAsked() {
        let environment = ProcessInfo.processInfo.environment
        guard let folder = environment["FARSI_SNAPSHOT"] else { return }
        if let appearance = environment["FARSI_APPEARANCE"] {
            NSApp.appearance = NSAppearance(named: appearance == "light" ? .aqua : .darkAqua)
        }
        NSApp.activate()
        Task { await watchForPauses() }
        Task {
            try? await Task.sleep(for: .seconds(1))
            if let model = AppModel.current {
                if environment["FARSI_ADD"] != nil { model.isAddingChat = true }
                if let parts = environment["FARSI_APP_ID"]?.split(separator: ":").map(String.init), parts.count == 2,
                    let appID = TelegramAppID(id: parts[0], hash: parts[1])
                {
                    print("Before:", model.session.step)
                    try? model.session.submit(appID: appID)
                }
                if let position = environment["FARSI_CHAT"].flatMap(Int.init), model.chats.indices.contains(position) {
                    model.selection = model.chats[position].id
                }
                try? await Task.sleep(for: .seconds(1.5))
                for _ in 0..<(environment["FARSI_SCROLL"].flatMap(Int.init) ?? 0) { await scrollToTop() }
                for item in (environment["FARSI_HELP"] ?? "").split(separator: ",") {
                    let parts = item.split(separator: ":")
                    guard let messages = model.openChat?.messages, parts.count == 2, let fromEnd = Int(parts[0]),
                        let kind = HelpKind(rawValue: String(parts[1])), messages.count >= fromEnd
                    else { continue }
                    Task { await messages[messages.count - fromEnd].toggle(kind) }
                }
                let retry = (environment["FARSI_RETRY"] ?? "").split(separator: ":", maxSplits: 2).map(String.init)
                if retry.count == 3, let fromEnd = Int(retry[0]), let kind = HelpKind(rawValue: retry[1]),
                    let messages = model.openChat?.messages, messages.count >= fromEnd
                {
                    let message = messages[messages.count - fromEnd]
                    while message[kind].current == nil, message[kind].problem == nil {
                        try? await Task.sleep(for: .milliseconds(100))
                    }
                    await message.tryAgain(kind, note: retry[2])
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

    private static func scrollToTop() async {
        guard let chat = AppModel.current?.openChat,
            let scroller = NSApp.windows.compactMap(\.contentView).lazy.flatMap(scrollViews).max(by: {
                $0.frame.width < $1.frame.width
            })
        else { return print("No scroll view found") }
        let before = chat.messages.count
        // A little below the top, as a reader would be when the next page starts loading.
        scroller.contentView.scroll(to: NSPoint(x: 0, y: 500))
        scroller.reflectScrolledClipView(scroller.contentView)
        try? await Task.sleep(for: .milliseconds(200))
        // The first message to start on screen, which should still be in the same place afterwards.
        guard let (watched, place) = places.filter({ $0.value >= 0 }).min(by: { $0.value < $1.value }) else {
            return print("No message on screen")
        }
        try? await Task.sleep(for: .seconds(1.3))
        print(
            "Messages \(before) → \(chat.messages.count); message \(watched) moved from \(Int(place)) to",
            "\(places[watched].map { String(Int($0)) } ?? "off screen"); longest pause \(longestPause.formatted(.units(allowed: [.milliseconds])))")
        longestPause = .zero
    }

    /// The longest the app has been too busy to respond.
    private static var longestPause = Duration.zero

    private static func watchForPauses() async {
        let clock = ContinuousClock()
        while !Task.isCancelled {
            let start = clock.now
            try? await Task.sleep(for: .milliseconds(5))
            longestPause = max(longestPause, clock.now - start)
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
