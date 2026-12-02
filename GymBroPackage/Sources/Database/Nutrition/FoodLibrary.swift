import Foundation
import SQLiteData

/// Every saved food, the ones eaten most recently first, so logging a usual meal takes one tap.
nonisolated public struct FoodLibrary: Equatable, Sendable {
    public var foods: [Food] = []

    public init() {}
}

extension FoodLibrary {

    nonisolated public struct Request: FetchKeyRequest {
        public init() {}

        public func fetch(_ db: Database) throws -> FoodLibrary {
            let foods = try Food.all.fetchAll(db)
            var lastEaten: [Food.ID: Date] = [:]
            for entry in try MealEntry.all.fetchAll(db) {
                lastEaten[entry.foodID] = max(lastEaten[entry.foodID] ?? .distantPast, entry.date)
            }
            var library = FoodLibrary()
            library.foods = foods.sorted { lhs, rhs in
                let left = lastEaten[lhs.id] ?? .distantPast
                let right = lastEaten[rhs.id] ?? .distantPast
                if left != right { return left > right }
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
            return library
        }
    }
}
