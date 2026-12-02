import Foundation
import SQLiteData

/// Calories and macros, for a food entry, a supplement or a whole day.
nonisolated public struct Macros: Equatable, Sendable {
    public var kcal = 0.0
    public var proteinG = 0.0
    public var carbsG = 0.0
    public var fatG = 0.0

    public init(kcal: Double = 0, proteinG: Double = 0, carbsG: Double = 0, fatG: Double = 0) {
        self.kcal = kcal
        self.proteinG = proteinG
        self.carbsG = carbsG
        self.fatG = fatG
    }

    public static func + (lhs: Self, rhs: Self) -> Self {
        Self(
            kcal: lhs.kcal + rhs.kcal,
            proteinG: lhs.proteinG + rhs.proteinG,
            carbsG: lhs.carbsG + rhs.carbsG,
            fatG: lhs.fatG + rhs.fatG
        )
    }

    public static func += (lhs: inout Self, rhs: Self) {
        lhs = lhs + rhs
    }

    public func scaled(by factor: Double) -> Self {
        Self(kcal: kcal * factor, proteinG: proteinG * factor, carbsG: carbsG * factor, fatG: fatG * factor)
    }
}

extension Food {
    /// The nutrition of one serving.
    public var macros: Macros {
        Macros(kcal: kcal, proteinG: proteinG, carbsG: carbsG, fatG: fatG)
    }
}

extension Supplement {
    /// The nutrition of one dose.
    public var macros: Macros {
        Macros(kcal: kcal, proteinG: proteinG, carbsG: carbsG, fatG: fatG)
    }
}

/// A meal entry with its food resolved and its numbers worked out for the servings eaten.
nonisolated public struct LoggedFood: Equatable, Identifiable, Sendable {
    public var id: MealEntry.ID
    public var meal: MealKind
    public var name: String
    public var servingLabel: String
    public var servings: Double
    /// Totals for `servings`, not for one serving.
    public var macros: Macros

    public init(
        id: MealEntry.ID, meal: MealKind, name: String, servingLabel: String, servings: Double, macros: Macros
    ) {
        self.id = id
        self.meal = meal
        self.name = name
        self.servingLabel = servingLabel
        self.servings = servings
        self.macros = macros
    }
}

/// Everything the Nutrition tab shows for one day. Read in one transaction by `NutritionDay.Request`
/// and re-read whenever a meal, supplement, workout, routine schedule or the targets change.
nonisolated public struct NutritionDay: Equatable, Sendable {
    /// Start of the day this describes.
    public var day = Date()
    public var entries: [LoggedFood] = []
    /// Macros of the supplements ticked off that day.
    public var supplementMacros = Macros()
    public var targets = NutritionTarget(id: NutritionTarget.singletonID)
    /// A finished workout that day, or a routine scheduled for its weekday.
    public var isTrainingDay = false
    /// Total calories for the seven days ending on `day`, oldest first.
    public var weekKcal: [Double] = Array(repeating: 0, count: 7)

    public init() {}

    public var foodMacros: Macros { entries.reduce(Macros()) { $0 + $1.macros } }

    public var total: Macros { foodMacros + supplementMacros }

    public var kcalTarget: Double { isTrainingDay ? targets.trainingKcal : targets.restKcal }

    public func entries(for meal: MealKind) -> [LoggedFood] {
        entries.filter { $0.meal == meal }
    }
}

extension NutritionDay {

    nonisolated public struct Request: FetchKeyRequest {
        public var day: Date
        public var calendar: Calendar

        public init(day: Date, calendar: Calendar) {
            self.day = day
            self.calendar = calendar
        }

        public func fetch(_ db: Database) throws -> NutritionDay {
            let start = calendar.startOfDay(for: day)
            let end = calendar.day(byAdding: 1, to: start)
            let weekStart = calendar.day(byAdding: -6, to: start)

            let foods = try Dictionary(uniqueKeysWithValues: Food.all.fetchAll(db).map { ($0.id, $0) })
            let supplements = try Dictionary(uniqueKeysWithValues: Supplement.all.fetchAll(db).map { ($0.id, $0) })
            let entries = try MealEntry.where { $0.date.gte(weekStart) && $0.date.lt(end) }.fetchAll(db)
            let logs = try SupplementLog.where { $0.day.gte(weekStart) && $0.day.lt(end) }.fetchAll(db)

            var result = NutritionDay()
            result.day = start
            result.targets = try NutritionTarget.current(db)

            var kcalByDay: [Date: Double] = [:]
            var logged: [(date: Date, food: LoggedFood)] = []
            for entry in entries {
                guard let food = foods[entry.foodID] else { continue }
                let macros = food.macros.scaled(by: entry.servings)
                let entryDay = calendar.startOfDay(for: entry.date)
                kcalByDay[entryDay, default: 0] += macros.kcal
                if entryDay == start {
                    logged.append(
                        (
                            entry.date,
                            LoggedFood(
                                id: entry.id,
                                meal: entry.meal,
                                name: food.name,
                                servingLabel: food.servingLabel,
                                servings: entry.servings,
                                macros: macros
                            )
                        )
                    )
                }
            }
            result.entries = logged.sorted { $0.date < $1.date }.map { $0.food }

            for log in logs {
                guard let supplement = supplements[log.supplementID] else { continue }
                let logDay = calendar.startOfDay(for: log.day)
                kcalByDay[logDay, default: 0] += supplement.kcal
                if logDay == start { result.supplementMacros += supplement.macros }
            }

            result.weekKcal = (0..<7).map { kcalByDay[calendar.day(byAdding: $0 - 6, to: start)] ?? 0 }

            let scheduled = try Set(RoutineSchedule.select(\.weekday).fetchAll(db))
            let workouts =
                try Workout
                .where { $0.finishedAt.isNot(nil) && $0.startedAt.gte(start) && $0.startedAt.lt(end) }
                .select { $0.id }
                .fetchAll(db)
            result.isTrainingDay = scheduled.contains(calendar.mondayIndex(of: start) + 1) || !workouts.isEmpty
            return result
        }
    }
}
