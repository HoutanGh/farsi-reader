import SwiftUI

/// Goes straight to the newest message from further up a chat.
struct NewestButton: View {
    let action: () -> Void
    @Environment(\.theme) private var theme

    var body: some View {
        Button(action: action) {
            // Styled here, as the glass button puts its own font and colour on a plain title.
            Label {
                Text("Newest").font(theme.font(13, weight: .medium))
            } icon: {
                Image(systemName: "arrow.down").font(.system(size: 12, weight: .medium))
            }
            .foregroundStyle(theme.ink)
        }
        .buttonStyle(.glass)
        .controlSize(.large)
        .help("Go to the newest message")
        .padding(18)
    }
}
