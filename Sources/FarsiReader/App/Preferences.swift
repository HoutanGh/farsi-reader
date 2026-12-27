import SwiftUI

enum Preferences {
    static let textSize = "persianTextSize"
    static let theme = "theme"
    static let brightness = "brightness"
    static let showsBots = "showsBots"
    static let lastChat = "lastChat"
    static let defaultTextSize = 22.0
}

extension EnvironmentValues {
    /// The size of the Persian. Everything else is sized from it.
    @Entry var persianTextSize = Preferences.defaultTextSize
}
