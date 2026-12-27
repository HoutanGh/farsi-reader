import SwiftUI

/// Something that went wrong with a translation, with a way to have another go.
struct ProblemLabel: View {
    let problem: String
    let retry: () -> Void
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(problem, systemImage: "exclamationmark.triangle")
                .foregroundStyle(.red)
                .textSelection(.enabled)
            Button("Retry", action: retry)
                .buttonStyle(.link)
        }
        .font(theme.label)
    }
}
