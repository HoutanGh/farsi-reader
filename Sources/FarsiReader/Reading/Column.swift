import ReaderCore
import SwiftUI

/// Views one under another, each as tall as it needs to be.
///
/// A chat can be hundreds of paragraphs, all measured again whenever the window or sidebar changes width.
/// `VStack` and `HStack` first try each view at several sizes to see how flexible it is, which made that
/// slow enough to see. These only ask once, at the width there is.
struct Column: Layout {
    var alignment = HorizontalAlignment.leading
    var spacing = 0.0
    /// Told where each view ends up.
    var places: RowPlaces?

    /// The heights for the last widths used, as SwiftUI often asks twice, and the sidebar goes back and forth.
    typealias Cache = [Double: [CGSize]]

    func makeCache(subviews: Subviews) -> Cache { [:] }
    func updateCache(_ cache: inout Cache, subviews: Subviews) { cache = [:] }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        let width = proposal.usableWidth
        let sizes = sizes(width: width, subviews: subviews, cache: &cache)
        let gaps = spacing * Double(max(subviews.count - 1, 0))
        return CGSize(width: width, height: sizes.reduce(gaps) { $0 + $1.height })
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        let sizes = sizes(width: bounds.width, subviews: subviews, cache: &cache)
        places?.record(
            zip(subviews, sizes).map { .init(id: $0[RowID.self], height: $1.height + spacing) }, width: bounds.width)
        var y = bounds.minY
        for (subview, size) in zip(subviews, sizes) {
            let spare = bounds.width - size.width
            let x = alignment == .center ? spare / 2 : alignment == .trailing ? spare : 0
            subview.place(
                at: CGPoint(x: bounds.minX + x, y: y), proposal: ProposedViewSize(width: bounds.width, height: nil))
            y += size.height + spacing
        }
    }

    private func sizes(width: Double, subviews: Subviews, cache: inout Cache) -> [CGSize] {
        if let known = cache[width] { return known }
        let sizes = subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)) }
        if cache.count > 3 { cache = [:] }
        cache[width] = sizes
        return sizes
    }
}

/// Which message a row of a `Column` is, for finding it again in `RowPlaces`.
nonisolated struct RowID: LayoutValueKey {
    static let defaultValue: Int64? = nil
}

extension ProposedViewSize {
    /// The width to lay text out in. Without one, a typical width, as text is never wanted on a single line.
    nonisolated var usableWidth: Double {
        guard let width, width.isFinite else { return 900 }
        return max(width, 100)
    }
}
