import ReaderCore
import SwiftUI

/// A chat asked for with the `farsi` tool that hasn't been found yet.
struct ChatRequestRow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    let request: ChatRequest

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(request.link.text)
                .lineLimit(1)
                .truncationMode(.middle)
            Text(request.problem ?? "Looking for it…")
                .font(theme.font(11.5))
                .foregroundStyle(.secondary)
        }
        .selectionDisabled()
        .contextMenu {
            Button("Remove", systemImage: "trash", role: .destructive) { model.remove(request) }
        }
    }
}
