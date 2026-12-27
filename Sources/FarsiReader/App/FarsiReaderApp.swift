import SwiftUI

@main
struct FarsiReaderApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @AppStorage(Preferences.textSize) private var textSize = Preferences.defaultTextSize
    @AppStorage(Preferences.showsBots) private var showsBots = false

    var body: some Scene {
        Window("Farsi Reader", id: "main") {
            RootView()
                .environment(\.persianTextSize, textSize)
        }
        .defaultSize(width: 980, height: 760)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Add Chat…", systemImage: "plus", action: AppModel.addChat)
                    .keyboardShortcut("n")
            }
            CommandGroup(before: .toolbar) {
                Button("Bigger Text", systemImage: "textformat.size.larger") { changeTextSize(by: 2) }
                    .keyboardShortcut("+")
                Button("Smaller Text", systemImage: "textformat.size.smaller") { changeTextSize(by: -2) }
                    .keyboardShortcut("-")
                Toggle("Show Bots", isOn: $showsBots)
                Divider()
            }
            CommandGroup(after: .appSettings) {
                SignOutButton()
            }
        }
    }

    private func changeTextSize(by change: Double) {
        textSize = min(max(textSize + change, 14), 44)
    }
}
