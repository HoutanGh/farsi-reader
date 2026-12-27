import ReaderCore
import Testing

struct RowPlacesTests {
    @Test func `finds the same text after the width changes`() {
        let places = RowPlaces()
        places.record(heights: [100, 200, 50], width: 600)
        #expect(places.newPlace(of: 150) == nil)
        places.record(heights: [60, 100, 50], width: 900)
        places.record(heights: [60, 100, 50], width: 900)
        // A quarter of the way down the second row, before and after.
        #expect(places.newPlace(of: 150) == 85)
        // Only once for each change.
        #expect(places.newPlace(of: 150) == nil)
    }

    @Test func `leaves other changes alone`() {
        let places = RowPlaces()
        places.record(heights: [100, 200], width: 600)
        // Help opening.
        places.record(heights: [100, 260], width: 600)
        #expect(places.newPlace(of: 150) == nil)
        // Older messages arriving along with a new width.
        places.record(heights: [80, 100, 260], width: 900)
        #expect(places.newPlace(of: 150) == nil)
        places.record(heights: [40, 50, 130], width: 1200)
        #expect(places.newPlace(of: 5000) == nil)
    }
}
