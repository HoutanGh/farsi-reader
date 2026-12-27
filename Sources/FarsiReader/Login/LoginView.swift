import SwiftUI
import TelegramSource

/// Signing in, one step at a time. What's typed here goes to Telegram and nowhere else.
struct LoginView: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            switch model.session.step {
            case .appID:
                AppIDStep()
            case .connecting, .signedIn:
                ProgressView("Connecting to Telegram…")
                    .frame(maxWidth: .infinity)
            case .signingOut:
                ProgressView("Signing out…")
                    .frame(maxWidth: .infinity)
            case .phoneNumber:
                LoginStepView(
                    title: "Sign in to Telegram",
                    explanation: "Enter the phone number of your Telegram account, starting with + and the country code.",
                    prompt: "+44 7700 900123", action: "Send Code", contentType: .telephoneNumber
                ) { try await model.session.submit(phoneNumber: $0) } extra: {
                    ChangeAppIDButton()
                }
            case .code(let place):
                LoginStepView(
                    title: "Enter your code", explanation: "Telegram has sent a code by \(place).",
                    prompt: "Code", action: "Continue", contentType: .oneTimeCode
                ) { try await model.session.submit(code: $0) } extra: {
                    SessionButton("Send Another Code") { try await $0.resendCode() }
                }
                .id("code")
            case .emailCode(let address):
                LoginStepView(
                    title: "Enter your code", explanation: "Telegram has emailed a code to \(address).",
                    prompt: "Code", action: "Continue", contentType: .oneTimeCode
                ) { try await model.session.submit(code: $0) }
                .id("email code")
            case .password(let hint):
                LoginStepView(
                    title: "Enter your Telegram password",
                    explanation: hint.isEmpty
                        ? "Your account has two-step verification." : "Your account has two-step verification. Hint: \(hint)",
                    prompt: "Password", action: "Sign In", isSecret: true
                ) { try await model.session.submit(password: $0) }
                .id("password")
            case .stuck(let reason):
                Text("Telegram sign-in stopped")
                    .font(theme.title)
                Text(reason)
                    .foregroundStyle(.secondary)
                ChangeAppIDButton(title: "Start Again")
            }
        }
        .frame(maxWidth: 400)
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
