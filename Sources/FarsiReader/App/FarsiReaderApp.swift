import SwiftUI

@main
struct FarsiReaderApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @AppStorage(Preferences.textSize) private var textSize = Preferences.defaultTextSize
    @AppStorage(Preferences.showsBots) private var showsBots = false
    @AppStorage(Preferences.theme) private var themeID = Theme.firoozeh.id
    @AppStorage(Preferences.brightness) private var brightness = Brightness.light

    var body: some Scene {
        Window("Farsi Reader", id: "main") {
            RootView()
                .environment(\.persianTextSize, shownTextSize)
                .environment(\.theme, theme)
                .font(theme.label)
                .tint(theme.accent)
                .onChange(of: shownBrightness, initial: true) { shownBrightness.apply() }
        }
        .defaultSize(width: 1180, height: 800)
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

        Settings {
            SettingsView()
                .font(theme.label)
                .tint(theme.accent)
        }
    }

    private var shownTextSize: Double {
        #if DEBUG
        if let size = ProcessInfo.processInfo.environment["FARSI_TEXT_SIZE"].flatMap(Double.init) { return size }
        #endif
        return textSize
    }

    private var shownBrightness: Brightness {
        #if DEBUG
        if let name = ProcessInfo.processInfo.environment["FARSI_APPEARANCE"].flatMap(Brightness.init) { return name }
        #endif
        return brightness
    }

    private var theme: Theme {
        #if DEBUG
        if let id = ProcessInfo.processInfo.environment["FARSI_THEME"] { return .named(id) }
        #endif
        return .named(themeID)
    }

    private func changeTextSize(by change: Double) {
        textSize = min(max(textSize + change, 14), 44)
    }
}
