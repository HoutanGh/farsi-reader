import AppKit

/// Light or dark, whichever theme is chosen.
enum Brightness: String, CaseIterable {
    case light, dark, matchMac

    var name: String {
        switch self {
        case .light: "Light"
        case .dark: "Dark"
        case .matchMac: "Same as Mac"
        }
    }

    /// Changes every window at once, along with its title bar and pop-ups.
    func apply() {
        NSApp.appearance = switch self {
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        case .matchMac: nil
        }
    }
}
