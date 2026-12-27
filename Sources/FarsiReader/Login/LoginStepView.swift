import SwiftUI
import TelegramSource

/// One thing to type, and a button to send it.
struct LoginStepView<Extra: View>: View {
    @Environment(\.theme) private var theme
    let title: String
    let explanation: String
    let prompt: String
    let action: String
    var contentType: NSTextContentType?
    var isSecret = false
    let submit: (String) async throws -> Void
    @ViewBuilder var extra: Extra

    @State private var text = ""
    @State private var problem: String?
    @State private var isWorking = false
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(theme.title)
            Text(explanation)
                .foregroundStyle(.secondary)
        }
        VStack(alignment: .leading, spacing: 8) {
            if isSecret {
                SecureField(prompt, text: $text)
                    .focused($isFocused)
            } else {
                TextField(prompt, text: $text)
                    .textContentType(contentType)
                    .focused($isFocused)
            }
            if let problem {
                Label(problem, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
            }
        }
        .textFieldStyle(.roundedBorder)
        .controlSize(.large)
        .onSubmit(send)
        .onAppear { isFocused = true }
        HStack(spacing: 12) {
            Button(action, action: send)
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(isEmpty || isWorking)
            if isWorking {
                ProgressView()
                    .controlSize(.small)
            }
            Spacer()
            extra
        }
        .controlSize(.large)
    }

    private var isEmpty: Bool { text.trimmingCharacters(in: .whitespaces).isEmpty }

    private func send() {
        guard !isEmpty, !isWorking else { return }
        isWorking = true
        problem = nil
        Task {
            do { try await submit(isSecret ? text : text.trimmingCharacters(in: .whitespaces)) } catch {
                problem = error.localizedDescription
            }
            isWorking = false
        }
    }
}

extension LoginStepView where Extra == EmptyView {
    init(
        title: String, explanation: String, prompt: String, action: String, contentType: NSTextContentType? = nil,
        isSecret: Bool = false, submit: @escaping (String) async throws -> Void
    ) {
        self.init(
            title: title, explanation: explanation, prompt: prompt, action: action, contentType: contentType,
            isSecret: isSecret, submit: submit, extra: { EmptyView() })
    }
}
