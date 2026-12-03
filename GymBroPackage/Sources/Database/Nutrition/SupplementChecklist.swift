import Foundation
import SQLiteData

/// One supplement and whether it has been taken on the day shown.
nonisolated public struct SupplementRow: Equatable, Identifiable, Sendable {
    public var supplement: Supplement
    public var isTaken: Bool

    public var id: Supplement.ID { supplement.id }

    public init(supplement: Supplement, isTaken: Bool) {
        self.supplement = supplement
        self.isTaken = isTaken
    }

    /// Stock is tracked and at most a week is left, counting one dose a day.
    public var isRunningLow: Bool {
        supplement.containerServings > 0 && supplement.servingsLeft <= SupplementChecklist.lowStockDoses
    }
}

/// Today's supplements, ordered by when in the day they're taken.
nonisolated public struct SupplementChecklist: Equatable, Sendable {
    /// Doses left at which the checklist starts suggesting a reorder.
    public static let lowStockDoses = 7

    public var rows: [SupplementRow] = []

    public init() {}

    public var takenCount: Int { rows.count { $0.isTaken } }

    public var lowStock: [SupplementRow] { rows.filter(\.isRunningLow) }

    /// Rows for one timing, in name order.
    public func rows(for timing: SupplementTiming) -> [SupplementRow] {
        rows.filter { $0.supplement.timing == timing }
    }

    /// The timings that have at least one supplement, in checklist order.
    public var timings: [SupplementTiming] {
        var seen: [SupplementTiming] = []
        for row in rows where !seen.contains(row.supplement.timing) { seen.append(row.supplement.timing) }
        return seen
    }
}

extension SupplementChecklist {

    nonisolated public struct Request: FetchKeyRequest {
        public var day: Date
        public var calendar: Calendar

        public init(day: Date, calendar: Calendar) {
            self.day = day
            self.calendar = calendar
        }

        public func fetch(_ db: Database) throws -> SupplementChecklist {
            let start = calendar.startOfDay(for: day)
            let end = calendar.day(byAdding: 1, to: start)
            let supplements = try Supplement.all.fetchAll(db)
            let taken = try Set(
                SupplementLog
                    .where { $0.day.gte(start) && $0.day.lt(end) }
                    .select { $0.supplementID }
                    .fetchAll(db)
            )

            var checklist = SupplementChecklist()
            checklist.rows = supplements
                .sorted { lhs, rhs in
                    if lhs.timing.order != rhs.timing.order { return lhs.timing.order < rhs.timing.order }
                    return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
                }
                .map { SupplementRow(supplement: $0, isTaken: taken.contains($0.id)) }
            return checklist
        }
    }
}

extension Supplement {

    /// Ticks a supplement off for `day` (the start of the day), or undoes it, keeping the stock count in step.
    /// Does nothing if it is already in the requested state.
    public static func setTaken(_ db: Database, id: Supplement.ID, taken: Bool, day: Date, logID: UUID) throws {
        let existing = try SupplementLog
            .where { $0.supplementID.eq(id) && $0.day.eq(day) }
            .select { $0.id }
            .fetchAll(db)
        guard taken == existing.isEmpty else { return }

        let supplement = try Supplement.find(id).fetchOne(db)
        if taken {
            try SupplementLog.insert { SupplementLog(id: logID, supplementID: id, day: day) }.execute(db)
        } else {
            try SupplementLog.where { $0.supplementID.eq(id) && $0.day.eq(day) }.delete().execute(db)
        }

        guard let supplement, supplement.containerServings > 0 else { return }
        let left =
            taken
            ? Swift.max(0, supplement.servingsLeft - 1)
            : Swift.min(supplement.containerServings, supplement.servingsLeft + 1)
        try Supplement.find(id).update { $0.servingsLeft = left }.execute(db)
    }
}
