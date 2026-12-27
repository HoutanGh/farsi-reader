import SwiftUI
import TelegramSource

/// Asks for the free ID that lets this copy of the app talk to Telegram.
struct AppIDStep: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    @State private var id = ""
    @State private var hash = ""
    @State private var problem: String?

    private static let website = URL(string: "https://my.telegram.org/apps")

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Connect to Telegram")
                .font(theme.title)
            Text("Telegram gives each app its own free ID. You only need to do this once.")
                .foregroundStyle(.secondary)
        }
        VStack(alignment: .leading, spacing: 6) {
            Text("1. Sign in at my.telegram.org with your phone number.")
            Text("2. Open “API development tools” and create an app. Any title and short name will do.")
            Text("3. Copy the api_id and api_hash here.")
            if let website = Self.website {
                Link("Open my.telegram.org", destination: website)
                    .padding(.top, 4)
            }
        }
        VStack(alignment: .leading, spacing: 8) {
            TextField("api_id", text: $id, prompt: Text("api_id (a number)"))
            SecureField("api_hash", text: $hash, prompt: Text("api_hash (32 letters and numbers)"))
            if let problem {
                Label(problem, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
            }
            Text("Both are kept in this Mac's keychain.")
                .font(theme.label)
                .foregroundStyle(.secondary)
        }
        .textFieldStyle(.roundedBorder)
        .controlSize(.large)
        .onSubmit(send)
        Button("Continue", action: send)
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
            .disabled(id.isEmpty || hash.isEmpty)
    }

    private func send() {
        guard let appID = TelegramAppID(id: id, hash: hash) else {
            problem = "The api_id is a number, and the api_hash has 32 letters and numbers."
            return
        }
        do { try model.session.submit(appID: appID) } catch { problem = error.localizedDescription }
    }
}
