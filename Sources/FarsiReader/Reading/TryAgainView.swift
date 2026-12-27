import ReaderCore
import SwiftUI

/// Says what looks wrong, if the reader knows, and asks for a second opinion.
struct TryAgainView: View {
    let paragraph: ParagraphModel
    let kinds: [HelpKind]
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    @State private var kind: HelpKind
    @State private var note = ""

    init(paragraph: ParagraphModel, kinds: [HelpKind]) {
        self.paragraph = paragraph
        self.kinds = kinds
        _kind = State(initialValue: kinds.last ?? .english)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("What looks wrong?")
                .font(theme.font(15, weight: .semibold))
            if kinds.count > 1 {
                Picker("Check", selection: $kind) {
                    ForEach(kinds, id: \.self) { Text($0.title) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
            TextField("Optional, such as “I think ریپ means reply here”", text: $note, axis: .vertical)
                .lineLimit(2...5)
                .textFieldStyle(.roundedBorder)
            Text("A second model looks again and explains what it finds. You can also ask Claude about message \(paragraph.message.id) in a chat.")
                .font(theme.label)
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Try Again", action: tryAgain)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .controlSize(.regular)
        .padding(16)
        .frame(width: 340)
    }

    private func tryAgain() {
        Task { await paragraph.tryAgain(kind, note: note) }
        dismiss()
    }
}
