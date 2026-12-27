import ReaderCore
import SwiftUI

/// Says what looks wrong, if the reader knows, and asks for a second opinion.
struct TryAgainView: View {
    let message: MessageModel
    let kinds: [HelpKind]
    @Environment(\.dismiss) private var dismiss
    @State private var kind: HelpKind
    @State private var note = ""

    init(message: MessageModel, kinds: [HelpKind]) {
        self.message = message
        self.kinds = kinds
        _kind = State(initialValue: kinds.last ?? .english)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("What looks wrong?")
                .font(.headline)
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
            Text("A second model looks again and explains what it finds. You can also ask Claude about message \(message.id) in a chat.")
                .font(.callout)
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
        Task { await message.tryAgain(kind, note: note) }
        dismiss()
    }
}
