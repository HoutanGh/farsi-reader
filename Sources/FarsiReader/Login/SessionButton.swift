import SwiftUI
import TelegramSource

/// A small button that asks Telegram for something and shows a problem if there is one.
struct SessionButton: View {
    @Environment(AppModel.self) private var model
    let title: String
    let action: (TelegramSession) async throws -> Void

    init(_ title: String, action: @escaping (TelegramSession) async throws -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(title, action: perform)
            .buttonStyle(.link)
    }

    private func perform() {
        Task {
            do { try await action(model.session) } catch { model.problem = error.localizedDescription }
        }
    }
}

/// Goes back to entering the app ID.
struct ChangeAppIDButton: View {
    var title = "Change App ID"

    var body: some View {
        SessionButton(title) { try await $0.changeAppID() }
    }
}
