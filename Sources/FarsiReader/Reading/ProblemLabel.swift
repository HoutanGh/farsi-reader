import SwiftUI

/// Something that went wrong with a translation, with a way to have another go.
struct ProblemLabel: View {
    let problem: String
    let retry: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Label(problem, systemImage: "exclamationmark.triangle")
                .foregroundStyle(.red)
                .textSelection(.enabled)
            Button("Retry", action: retry)
                .buttonStyle(.link)
        }
        .font(.callout)
    }
}
