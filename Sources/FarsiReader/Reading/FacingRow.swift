import SwiftUI

/// The Persian on the left and its help on the right, both starting from the middle: Persian is read
/// away from it to the left, and Pinglish and English away from it to the right.
struct FacingRow<Persian: View, Help: View>: View {
    @ViewBuilder var persian: Persian
    @ViewBuilder var help: Help

    var body: some View {
        FacingLayout {
            persian
            help
        }
    }
}

/// Puts its first view left of the middle and its second, if there is one, right of it, with their first
/// lines level. Like `Column`, it only measures each once.
private struct FacingLayout: Layout {
    private static let gutter = 28.0

    struct Sides {
        var width: Double
        var sizes: [CGSize]
        var tops: [CGFloat]
        var height: Double
    }

    func makeCache(subviews: Subviews) -> Sides? { nil }
    func updateCache(_ cache: inout Sides?, subviews: Subviews) { cache = nil }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Sides?) -> CGSize {
        let width = proposal.usableWidth
        return CGSize(width: width, height: sides(width: width, subviews: subviews, cache: &cache).height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Sides?) {
        let sides = sides(width: bounds.width, subviews: subviews, cache: &cache)
        for (index, subview) in subviews.enumerated() {
            let x = index == 0 ? bounds.midX - Self.gutter - sides.sizes[index].width : bounds.midX + Self.gutter
            subview.place(
                at: CGPoint(x: x, y: bounds.minY + sides.tops[index]), proposal: Self.half(of: bounds.width))
        }
    }

    private func sides(width: Double, subviews: Subviews, cache: inout Sides?) -> Sides {
        if let cache, cache.width == width { return cache }
        let measured = subviews.map { $0.dimensions(in: Self.half(of: width)) }
        let baselines = measured.map { $0[VerticalAlignment.firstTextBaseline] }
        let tops = baselines.map { (baselines.max() ?? 0) - $0 }
        let sides = Sides(
            width: width, sizes: measured.map { CGSize(width: $0.width, height: $0.height) }, tops: tops,
            height: zip(measured, tops).map { $0.height + $1 }.max() ?? 0)
        cache = sides
        return sides
    }

    private static func half(of width: Double) -> ProposedViewSize {
        ProposedViewSize(width: max(width / 2 - gutter, 0), height: nil)
    }
}
