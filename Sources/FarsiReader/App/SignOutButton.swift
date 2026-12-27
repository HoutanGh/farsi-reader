import SwiftUI
import TelegramSource

/// The menu item that ends this app's Telegram sign-in.
struct SignOutButton: View {
    var body: some View {
        Button("Sign Out of Telegram…", action: signOut)
            .disabled(AppModel.current?.session.step != .signedIn)
    }

    private func signOut() {
        guard let model = AppModel.current else { return }
        let alert = NSAlert()
        alert.messageText = "Sign out of Telegram?"
        alert.informativeText = """
            Farsi Reader will stop getting messages. Your saved messages and translations stay on this Mac, and Telegram \
            on your other devices isn't affected.
            """
        alert.addButton(withTitle: "Sign Out")
        alert.addButton(withTitle: "Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        Task {
            do { try await model.session.signOut() } catch { model.problem = error.localizedDescription }
        }
    }
}
