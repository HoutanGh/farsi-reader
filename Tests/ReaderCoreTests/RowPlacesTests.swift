import ReaderCore
import Testing

struct RowPlacesTests {
    private let places = RowPlaces()

    /// Lays out messages of these heights, and returns how tall the chat is with the space at its end.
    private func lay(_ rows: [(id: Int64?, height: Double)], width: Double = 600) -> Double {
        places.record(rows.map { .init(id: $0.id, height: $0.height) }, width: width)
        return rows.reduce(24) { $0 + $1.height }
    }

    @Test func `finds the same text after the width changes`() {
        let old = lay([(1, 100), (2, 200), (3, 50)])
        let new = lay([(1, 60), (2, 100), (3, 50)], width: 900)
        // A quarter of the way down the second row, before and after.
        #expect(places.newPlace(of: 150, oldHeight: old, newHeight: new) == 85)
    }

    @Test func `follows a message when others arrive above it`() {
        let old = lay([(nil, 44), (5, 100), (6, 100)])
        let new = lay([(nil, 44), (3, 70), (4, 80), (5, 100), (6, 100)])
        #expect(places.newPlace(of: 160, oldHeight: old, newHeight: new) == 310)
    }

    @Test func `follows a message when those above it go while others arrive below`() {
        let old = lay([(nil, 44), (1, 100), (2, 100), (3, 100)])
        let new = lay([(nil, 44), (3, 100), (4, 300), (5, 300)])
        #expect(places.newPlace(of: 250, oldHeight: old, newHeight: new) == 50)
    }

    @Test func `keeps the words still when the first message loses its heading`() {
        let old = lay([(nil, 44), (5, 140), (6, 100)])
        let new = lay([(nil, 44), (4, 80), (5, 100), (6, 100)])
        // Thirty from the end of message 5, before and after.
        #expect(places.newPlace(of: 154, oldHeight: old, newHeight: new) == 194)
    }

    @Test func `help opening pushes down what's below it`() {
        let old = lay([(1, 100), (2, 200), (3, 50)])
        let new = lay([(1, 100), (2, 260), (3, 50)])
        #expect(places.newPlace(of: 150, oldHeight: old, newHeight: new) == 150)
    }

    @Test func `follows the next message when the one being read is deleted`() {
        let old = lay([(1, 100), (2, 200), (3, 50)])
        let new = lay([(1, 100), (3, 50)])
        #expect(places.newPlace(of: 150, oldHeight: old, newHeight: new) == -50)
    }

    @Test func `goes by the heights it's asked about, however many times the chat was laid out`() {
        let old = lay([(5, 100), (6, 100)])
        _ = lay([(4, 10), (5, 100), (6, 100)])
        let new = lay([(4, 80), (5, 100), (6, 100)])
        #expect(places.newPlace(of: 150, oldHeight: old, newHeight: new) == 230)
        #expect(places.newPlace(of: 150, oldHeight: 5000, newHeight: new) == nil)
        #expect(places.newPlace(of: 5000, oldHeight: old, newHeight: new) == nil)
    }
}
