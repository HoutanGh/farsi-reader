import SwiftUI

/// The app's colours and its font for Latin letters. Persian is always in the system's Arabic font,
/// which has every Persian letter and stays clear at any size.
struct Theme: Identifiable, Hashable {
    let id: String
    let name: String
    /// A font family that comes with macOS and has the letters Pinglish needs, such as â.
    let fontFamily: String
    /// Behind the Persian.
    let page: Color
    /// Behind the Pinglish and English, like the facing page of a bilingual book.
    let facingPage: Color
    let ink: Color
    /// For names, times and notes.
    let quietInk: Color
    /// For Pinglish, and whatever is switched on.
    let accent: Color

    func font(_ size: Double, weight: Font.Weight = .regular) -> Font {
        .custom(fontFamily, fixedSize: size).weight(weight)
    }

    /// Small print: names, times, notes and buttons.
    var label: Font { font(13) }
    var title: Font { font(22, weight: .semibold) }
}

extension Theme {
    /// Turquoise tile and lapis.
    static let firoozeh = Theme(
        id: "firoozeh", name: "Firoozeh", fontFamily: "Avenir Next",
        page: Color(light: 0xFBFDFD, dark: 0x0D1828), facingPage: Color(light: 0xEDF5F5, dark: 0x13233A),
        ink: Color(light: 0x10243F, dark: 0xE4EDF4), quietInk: Color(light: 0x4C6073, dark: 0x9FB3C6),
        accent: Color(light: 0x07656F, dark: 0x56D3CC))

    /// Pomegranate.
    static let anar = Theme(
        id: "anar", name: "Anâr", fontFamily: "Charter",
        page: Color(light: 0xFFFFFF, dark: 0x1A1115), facingPage: Color(light: 0xF8F1F4, dark: 0x25181E),
        ink: Color(light: 0x2B1520, dark: 0xF3E8EC), quietInk: Color(light: 0x6E5762, dark: 0xBBA5AE),
        accent: Color(light: 0xA3123A, dark: 0xFF93A9))

    static let all = [firoozeh, anar]

    static func named(_ id: String) -> Theme { all.first { $0.id == id } ?? firoozeh }
}

extension EnvironmentValues {
    @Entry var theme = Theme.firoozeh
}

extension Color {
    /// Follows the Mac's light or dark appearance.
    fileprivate init(light: Int, dark: Int) {
        self.init(
            nsColor: NSColor(name: nil) { appearance in
                let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
                let hex = isDark ? dark : light
                return NSColor(
                    srgbRed: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255,
                    blue: Double(hex & 0xFF) / 255, alpha: 1)
            })
    }
}
