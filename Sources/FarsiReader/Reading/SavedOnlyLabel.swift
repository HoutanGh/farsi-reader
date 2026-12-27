import SwiftUI

/// Says that only saved messages are showing, and why.
struct SavedOnlyLabel: View {
    let problem: String

    var body: some View {
        Label("Showing saved messages. \(problem)", systemImage: "wifi.exclamationmark")
            .font(.callout)
            .foregroundStyle(.secondary)
            .padding(10)
            .frame(maxWidth: .infinity)
            .background(.bar)
    }
}
