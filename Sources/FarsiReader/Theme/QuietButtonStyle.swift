import SwiftUI

/// A small button that stays in the background, as there's a pair beside every paragraph.
struct QuietButtonStyle: ButtonStyle {
    var isOn: Bool
    var hasFill = true

    func makeBody(configuration: Configuration) -> some View {
        Face(configuration: configuration, isOn: isOn, hasFill: hasFill)
    }

    private struct Face: View {
        let configuration: Configuration
        let isOn: Bool
        let hasFill: Bool
        @Environment(\.theme) private var theme
        @State private var isHovered = false

        var body: some View {
            configuration.label
                .font(theme.font(12.5, weight: .medium))
                .foregroundStyle(isOn ? theme.accent : isHovered ? theme.ink : theme.quietInk)
                .padding(.horizontal, 10)
                .frame(minHeight: 24)
                .background((isOn ? theme.accent : theme.ink).opacity(fill), in: .rect(cornerRadius: 7))
                .contentShape([.interaction, .focusEffect], .rect(cornerRadius: 7))
                .onHover { isHovered = $0 }
        }

        private var fill: Double {
            let rest = !hasFill ? 0 : isOn ? 0.13 : 0.05
            return configuration.isPressed ? rest + 0.1 : isHovered ? rest + 0.05 : rest
        }
    }
}
