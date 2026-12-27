import Foundation

/// Remembers who wrote what, so each person is looked up once.
actor NameCache {
    struct Author: Sendable {
        var name: String
        var isBot: Bool
    }

    private var authors: [Int64: Author] = [:]

    func author(_ id: Int64, lookUp: @Sendable () async -> Author?) async -> Author? {
        if let known = authors[id] { return known }
        let found = await lookUp()
        authors[id] = found
        return found
    }
}
