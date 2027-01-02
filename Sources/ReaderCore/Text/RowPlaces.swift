import Synchronization

/// Remembers where each row of a chat starts, so that the text being read can be found again after rows
/// come or go above it, or after the text is wrapped to a new width and every row changes height.
public final class RowPlaces: Sendable {
    public struct Row: Equatable, Sendable {
        /// Nil for rows that aren't messages.
        public var id: Int64?
        public var height: Double

        public init(id: Int64?, height: Double) {
            self.id = id
            self.height = height
        }
    }

    private struct Layout: Equatable {
        var width: Double
        var rows: [Row]
        /// Where each row starts, and then where the last one ends.
        var edges: [Double]

        func index(of id: Int64) -> Int? { rows.firstIndex { $0.id == id } }
    }

    /// The last few, newest last. SwiftUI can lay a chat out more than once before it says that it changed.
    private let layouts = Mutex<[Layout]>([])

    public init() {}

    /// Takes in the rows each time they are laid out.
    public func record(_ rows: [Row], width: Double) {
        var edges = [0.0]
        for row in rows { edges.append(edges[edges.count - 1] + row.height) }
        let layout = Layout(width: width, rows: rows, edges: edges)
        layouts.withLock { layouts in
            guard layouts.last != layout else { return }
            layouts = layouts.suffix(5) + [layout]
        }
    }

    /// Where the text that was at `offset` is now that the whole chat has gone from one height to another.
    /// Nil if that isn't known.
    public func newPlace(of offset: Double, oldHeight: Double, newHeight: Double) -> Double? {
        layouts.withLock { layouts in
            guard let now = layouts.last else { return nil }
            // Whatever is around the rows, such as space at the end, stays the same.
            let rest = newHeight - now.edges[now.rows.count]
            guard
                let before = layouts.dropLast().last(where: { abs($0.edges[$0.rows.count] + rest - oldHeight) < 1 }),
                let first = before.edges.lastIndex(where: { $0 <= offset }), first < before.rows.count
            else { return nil }
            // If the row itself has gone, the next one that's still there is followed instead.
            for row in first..<before.rows.count {
                guard let id = before.rows[row].id, let new = now.index(of: id) else { continue }
                let distance = offset - before.edges[row]
                let (oldRow, newRow) = (before.rows[row].height, now.rows[new].height)
                if row == first, before.width != now.width {
                    return now.edges[new] + (oldRow > 0 ? distance / oldRow : 0) * newRow
                }
                // The first message has a heading that it loses when others arrive above it. Otherwise a
                // row only changes because help opened in it, which pushes down what's below.
                let hasNewNeighbour = row > 0 && new > 0 && before.rows[row - 1].id != now.rows[new - 1].id
                return now.edges[new] + distance + (hasNewNeighbour ? newRow - oldRow : 0)
            }
            return nil
        }
    }
}
