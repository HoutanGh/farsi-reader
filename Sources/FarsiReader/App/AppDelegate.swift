import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        #if DEBUG
        DebugSnapshot.runIfAsked()
        #endif
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationDidBecomeActive(_ notification: Notification) {
        AppModel.current?.catchUp()
    }

    /// Gives Telegram's library a moment to finish saving, so the sign-in isn't damaged.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let session = AppModel.current?.session else { return .terminateNow }
        Task {
            await withTaskGroup { group in
                group.addTask { await session.close() }
                group.addTask { try? await Task.sleep(for: .seconds(3)) }
                await group.next()
                sender.reply(toApplicationShouldTerminate: true)
            }
        }
        return .terminateLater
    }
}
