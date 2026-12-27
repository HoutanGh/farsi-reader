import SwiftUI

/// Says that only saved messages are showing, and why.
struct SavedOnlyLabel: View {
    let problem: String
    @Environment(\.theme) private var theme

    var body: some View {
        Label("Showing saved messages. \(problem)", systemImage: "wifi.exclamationmark")
            .font(theme.label)
            .foregroundStyle(.secondary)
            .padding(10)
            .frame(maxWidth: .infinity)
            .background(.bar)
    }
}
