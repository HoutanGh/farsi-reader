import SwiftUI
import TelegramSource

/// Says when Telegram can't be reached. Shows nothing when all is well.
struct ConnectionLabel: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if model.session.step == .connecting || (model.session.step == .signedIn && !model.session.isOnline) {
            Label("Connecting to Telegram…", systemImage: "wifi.exclamationmark")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
