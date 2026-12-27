import SwiftUI

/// A theme to choose, shown as the reading window in miniature.
struct ThemeButton: View {
    let theme: Theme
    let isChosen: Bool
    let choose: () -> Void

    var body: some View {
        Button(action: choose) {
            VStack(spacing: 8) {
                HStack(spacing: 0) {
                    Text(verbatim: "سلام")
                        .font(.system(size: 22))
                        .foregroundStyle(theme.ink)
                        .padding(.trailing, 14)
                        .frame(width: 95, height: 92, alignment: .trailing)
                        .background(theme.page)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: "salâm")
                            .italic()
                            .foregroundStyle(theme.accent)
                        Text(verbatim: "hello")
                            .foregroundStyle(theme.ink)
                    }
                    .font(theme.font(17))
                    .padding(.leading, 14)
                    .frame(width: 95, height: 92, alignment: .leading)
                    .background(theme.facingPage)
                }
                .clipShape(.rect(cornerRadius: 10))
                .overlay {
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(isChosen ? theme.accent : theme.quietInk.opacity(0.3), lineWidth: isChosen ? 3 : 1)
                }
                Label(theme.name, systemImage: isChosen ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isChosen ? theme.accent : theme.quietInk)
                    .font(theme.font(13, weight: .medium))
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(theme.name)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}
