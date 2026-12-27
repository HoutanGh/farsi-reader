import SwiftUI

/// The date, across the middle of the window.
struct DayHeading: View {
    let date: Date
    @Environment(\.theme) private var theme

    var body: some View {
        Text(date, format: .dateTime.weekday(.wide).day().month(.wide))
            .font(theme.font(12.5, weight: .medium))
            .foregroundStyle(theme.quietInk)
            .padding(.horizontal, 14)
            .padding(.vertical, 5)
            .background(theme.page, in: .capsule)
            .overlay { Capsule().strokeBorder(theme.quietInk.opacity(0.25)) }
            .frame(maxWidth: .infinity)
            .padding(.top, 24)
            .padding(.bottom, 8)
            .accessibilityAddTraits(.isHeader)
    }
}
