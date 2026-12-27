import SwiftUI

/// The Settings window.
struct SettingsView: View {
    @AppStorage(Preferences.theme) private var themeID = Theme.firoozeh.id
    @AppStorage(Preferences.brightness) private var brightness = Brightness.light

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 16) {
                ForEach(Theme.all) { theme in
                    ThemeButton(theme: theme, isChosen: theme == .named(themeID)) { themeID = theme.id }
                }
            }
            Picker("Appearance", selection: $brightness) {
                ForEach(Brightness.allCases, id: \.self) { Text($0.name) }
            }
            .pickerStyle(.segmented)
            .fixedSize()
        }
        .padding(24)
    }
}
