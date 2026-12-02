import Dependencies
import DependenciesTestSupport
import Foundation
import SQLiteData
import Testing

@testable import Database

/// Food totals, supplement stock and training-day detection, on a fresh database, on Wednesday
/// 7 October 2026 (UTC).
@Suite(
    .dependencies {
        $0.uuid = .incrementing
        try $0.bootstrapDatabase()
    }
)
struct NutritionTests {
    @Dependency(\.defaultDatabase) var database

    @Test func emptyDayHasNothingAndDefaultTargets() throws {
        let day = try fetchDay()
        #expect(day.entries.isEmpty)
        #expect(day.total == Macros())
        #expect(day.targets == NutritionTarget(id: NutritionTarget.singletonID))
        #expect(day.weekKcal == Array(repeating: 0, count: 7))
        #expect(!day.isTrainingDay)
    }

    @Test func entriesScaleByServings() throws {
        try database.write { db in
            try db.seed {
                Food(id: UUID(1), name: "Oats", servingLabel: "100 g", kcal: 200, proteinG: 30, carbsG: 20, fatG: 4)
                MealEntry(id: UUID(1), date: wednesday(hour: 8), meal: .breakfast, foodID: UUID(1), servings: 1.5)
            }
        }
        let day = try fetchDay()
        #expect(day.entries.count == 1)
        #expect(day.entries.first?.name == "Oats")
        #expect(day.entries.first?.meal == .breakfast)
        #expect(day.total == Macros(kcal: 300, proteinG: 45, carbsG: 30, fatG: 6))
        #expect(day.entries(for: .breakfast).count == 1)
        #expect(day.entries(for: .dinner).isEmpty)
    }

    @Test func otherDaysAreLeftOutOfTheTotalsButCountInTheWeek() throws {
        try database.write { db in
            try db.seed {
                Food(id: UUID(1), name: "Rice", kcal: 100)
                MealEntry(id: UUID(1), date: wednesday(hour: 12), foodID: UUID(1))
                MealEntry(id: UUID(2), date: wednesday(hour: 12, daysAgo: 1), foodID: UUID(1), servings: 2)
                MealEntry(id: UUID(3), date: wednesday(hour: 12, daysAgo: 6), foodID: UUID(1), servings: 3)
                // Seven days back is outside the week.
                MealEntry(id: UUID(4), date: wednesday(hour: 12, daysAgo: 7), foodID: UUID(1), servings: 9)
            }
        }
        let day = try fetchDay()
        #expect(day.total.kcal == 100)
        #expect(day.weekKcal == [300, 0, 0, 0, 0, 200, 100])
    }

    @Test func supplementMacrosCountOnlyWhenTaken() throws {
        try database.write { db in
            try db.seed {
                Supplement(id: UUID(1), name: "Whey", kcal: 120, proteinG: 24)
                Supplement(id: UUID(2), name: "Creatine")
            }
            try Supplement.setTaken(db, id: UUID(2), taken: true, day: wednesday(), logID: UUID(10))
        }
        #expect(try fetchDay().supplementMacros == Macros())

        try database.write { db in
            try Supplement.setTaken(db, id: UUID(1), taken: true, day: wednesday(), logID: UUID(11))
        }
        #expect(try fetchDay().supplementMacros == Macros(kcal: 120, proteinG: 24))
    }

    @Test func routineScheduledForTheWeekdayMakesATrainingDay() throws {
        try database.write { db in
            try db.seed {
                Routine(id: UUID(1), name: "Pull")
                // 3 = Wednesday, counting from Monday = 1.
                RoutineSchedule(id: UUID(1), routineID: UUID(1), weekday: 3)
            }
        }
        #expect(try fetchDay().isTrainingDay)
        #expect(try fetchDay().kcalTarget == NutritionTarget(id: NutritionTarget.singletonID).trainingKcal)
        #expect(try fetchDay(on: wednesday(daysAgo: 1)).isTrainingDay == false)
    }

    @Test func savedTargetsReplaceTheDefaults() throws {
        try database.write { db in
            try NutritionTarget.upsert {
                NutritionTarget.Draft(
                    NutritionTarget(
                        id: NutritionTarget.singletonID, trainingKcal: 3000, restKcal: 2400, proteinG: 180,
                        carbsG: 320, fatG: 70)
                )
            }
            .execute(db)
        }
        let day = try fetchDay()
        #expect(day.targets.trainingKcal == 3000)
        #expect(day.targets.restKcal == 2400)
        #expect(day.kcalTarget == 2400)
    }

    @Test func tickingASupplementKeepsTheStockInStep() throws {
        try database.write { db in
            try db.seed {
                Supplement(id: UUID(1), name: "Creatine", containerServings: 30, servingsLeft: 30)
            }
        }
        func servingsLeft() throws -> Int? {
            try database.read { db in try Supplement.find(UUID(1)).select { $0.servingsLeft }.fetchOne(db) }
        }

        try database.write { db in
            try Supplement.setTaken(db, id: UUID(1), taken: true, day: wednesday(), logID: UUID(10))
        }
        #expect(try servingsLeft() == 29)

        // Ticking twice doesn't use a second dose.
        try database.write { db in
            try Supplement.setTaken(db, id: UUID(1), taken: true, day: wednesday(), logID: UUID(11))
        }
        #expect(try servingsLeft() == 29)

        try database.write { db in
            try Supplement.setTaken(db, id: UUID(1), taken: false, day: wednesday(), logID: UUID(12))
        }
        #expect(try servingsLeft() == 30)

        // Undoing something that wasn't ticked changes nothing.
        try database.write { db in
            try Supplement.setTaken(db, id: UUID(1), taken: false, day: wednesday(), logID: UUID(13))
        }
        #expect(try servingsLeft() == 30)
    }

    @Test func untrackedStockIsLeftAlone() throws {
        try database.write { db in
            try db.seed { Supplement(id: UUID(1), name: "Vitamin D") }
            try Supplement.setTaken(db, id: UUID(1), taken: true, day: wednesday(), logID: UUID(10))
        }
        let left = try database.read { db in try Supplement.find(UUID(1)).select { $0.servingsLeft }.fetchOne(db) }
        #expect(left == 0)
    }

    @Test func checklistOrdersByTimingAndFlagsLowStock() throws {
        try database.write { db in
            try db.seed {
                Supplement(id: UUID(1), name: "Magnesium", timing: .evening)
                Supplement(id: UUID(2), name: "Creatine", timing: .morning, containerServings: 30, servingsLeft: 5)
                Supplement(id: UUID(3), name: "Caffeine", timing: .preWorkout)
            }
            try Supplement.setTaken(db, id: UUID(3), taken: true, day: wednesday(), logID: UUID(10))
        }
        let checklist = try database.read { db in
            try SupplementChecklist.Request(day: wednesday(), calendar: nutritionCalendar).fetch(db)
        }
        #expect(checklist.rows.map(\.supplement.name) == ["Creatine", "Caffeine", "Magnesium"])
        #expect(checklist.takenCount == 1)
        #expect(checklist.timings == [.morning, .preWorkout, .evening])
        #expect(checklist.lowStock.map(\.supplement.name) == ["Creatine"])
    }

    @Test func foodLibraryListsTheLatestEatenFirst() throws {
        try database.write { db in
            try db.seed {
                Food(id: UUID(1), name: "Banana")
                Food(id: UUID(2), name: "Apple")
                Food(id: UUID(3), name: "Cherry")
                MealEntry(id: UUID(1), date: wednesday(hour: 9), foodID: UUID(1))
                MealEntry(id: UUID(2), date: wednesday(hour: 9, daysAgo: 2), foodID: UUID(3))
            }
        }
        let library = try database.read { db in try FoodLibrary.Request().fetch(db) }
        #expect(library.foods.map(\.name) == ["Banana", "Cherry", "Apple"])
    }

    @Test func deletingAFoodDeletesItsEntries() throws {
        try database.write { db in
            try db.seed {
                Food(id: UUID(1), name: "Oats")
                MealEntry(id: UUID(1), date: wednesday(hour: 8), foodID: UUID(1))
            }
            try Food.find(UUID(1)).delete().execute(db)
        }
        #expect(try fetchDay().entries.isEmpty)
    }

    // MARK: Helpers

    private func fetchDay(on day: Date? = nil) throws -> NutritionDay {
        try database.read { db in
            try NutritionDay.Request(day: day ?? wednesday(), calendar: nutritionCalendar).fetch(db)
        }
    }
}

private let nutritionCalendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    return calendar
}()

/// Wednesday 7 October 2026 in UTC, `daysAgo` days earlier, at `hour`.
private func wednesday(hour: Int = 0, daysAgo: Int = 0) -> Date {
    let start = Date(timeIntervalSince1970: 1_791_331_200)
    let day = nutritionCalendar.date(byAdding: .day, value: -daysAgo, to: start)!
    return nutritionCalendar.date(byAdding: .hour, value: hour, to: day)!
}
