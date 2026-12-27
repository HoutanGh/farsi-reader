import SwiftUI

/// Puts buttons at the left of a short message's line, or under it when there isn't room for both.
/// `ViewThatFits` would do this too, but it lays out every message twice, which shows in long chats.
struct SharedLineLayout: Layout {
    var spacing = 16.0
    var lineSpacing = 8.0

    private struct Arrangement {
        var isShared: Bool
        var buttons: CGSize
        var text: CGSize
    }

    private func arrange(_ subviews: Subviews, width: Double) -> Arrangement {
        let buttons = subviews[0].sizeThatFits(.unspecified)
        let line = subviews[1].sizeThatFits(.unspecified)
        if buttons.width + spacing + line.width <= width {
            return Arrangement(isShared: true, buttons: buttons, text: line)
        }
        let text = subviews[1].sizeThatFits(ProposedViewSize(width: width, height: nil))
        return Arrangement(isShared: false, buttons: buttons, text: text)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard subviews.count == 2 else { return .zero }
        let width = proposal.replacingUnspecifiedDimensions().width
        let arrangement = arrange(subviews, width: width)
        let height =
            arrangement.isShared
            ? max(arrangement.buttons.height, arrangement.text.height)
            : arrangement.text.height + lineSpacing + arrangement.buttons.height
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 2 else { return }
        let arrangement = arrange(subviews, width: bounds.width)
        if arrangement.isShared {
            let room = bounds.width - arrangement.buttons.width - spacing
            subviews[0].place(at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading, proposal: .unspecified)
            subviews[1].place(
                at: CGPoint(x: bounds.maxX, y: bounds.midY), anchor: .trailing,
                proposal: ProposedViewSize(width: room, height: arrangement.text.height))
        } else {
            subviews[1].place(
                at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: arrangement.text.height))
            subviews[0].place(
                at: CGPoint(x: bounds.minX, y: bounds.maxY), anchor: .bottomLeading, proposal: .unspecified)
        }
    }
}
