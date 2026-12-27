import Synchronization

/// Remembers where each row of a chat starts, so that the row being read can be found again after the
/// text has been wrapped to a new width and every row has changed height.
public final class RowPlaces: Sendable {
    private struct Places {
        var width = 0.0
        /// Where each row starts, and then where the last one ends.
        var edges: [Double] = []
    }

    private let places = Mutex<(now: Places, before: Places?)>((Places(), nil))

    public init() {}

    /// Takes in the rows' heights each time they are laid out.
    public func record(heights: [Double], width: Double) {
        var edges = [0.0]
        for height in heights { edges.append(edges[edges.count - 1] + height) }
        places.withLock { places in
            // SwiftUI often lays the same thing out twice.
            guard places.now.width != width || places.now.edges != edges else { return }
            let isRewrapped = places.now.width != width && places.now.edges.count == edges.count
            places.before = isRewrapped ? places.now : nil
            places.now = Places(width: width, edges: edges)
        }
    }

    /// Where the text that was at `offset` is now, if the width has changed since this was last asked.
    public func newPlace(of offset: Double) -> Double? {
        places.withLock { places in
            guard let before = places.before else { return nil }
            places.before = nil
            guard let row = before.edges.lastIndex(where: { $0 <= offset }), row + 1 < before.edges.count else { return nil }
            let height = before.edges[row + 1] - before.edges[row]
            let share = height > 0 ? (offset - before.edges[row]) / height : 0
            return places.now.edges[row] + share * (places.now.edges[row + 1] - places.now.edges[row])
        }
    }
}
