import Foundation
import SQLiteData

// Nutrition and supplements. Foods hold the numbers for one serving; every meal entry points at a
// food and says how many servings were eaten, so a food is typed in once and reused.

/// A food with the nutrition of one serving.
@Table("foods")
public struct Food: Hashable, Identifiable, Sendable {
    public let id: UUID
    public var name = ""
    /// What one serving is, e.g. "100 g" or "1 scoop".
    public var servingLabel = "1 serving"
    public var kcal = 0.0
    public var proteinG = 0.0
    public var carbsG = 0.0
    public var fatG = 0.0
}

/// One food eaten at one meal.
@Table("mealEntries")
public struct MealEntry: Hashable, Identifiable, Sendable {
    public let id: UUID
    /// When it was eaten; only the day matters for totals.
    public var date = Date()
    public var meal: MealKind = .snack
    public var foodID: Food.ID
    public var servings = 1.0
}

/// A supplement the user takes. Macros are per dose, for things like protein powder that count
/// towards the day's totals; leave them at zero for vitamins and the like.
@Table("supplements")
public struct Supplement: Hashable, Identifiable, Sendable {
    public let id: UUID
    public var name = ""
    /// Free text, e.g. "5 g" or "2 capsules".
    public var dose = ""
    public var timing: SupplementTiming = .morning
    /// Doses in a full container; 0 when stock isn't tracked.
    public var containerServings = 0
    public var servingsLeft = 0
    public var kcal = 0.0
    public var proteinG = 0.0
    public var carbsG = 0.0
    public var fatG = 0.0
}

/// A supplement taken on a day. The row exists while it's ticked off.
@Table("supplementLogs")
public struct SupplementLog: Hashable, Identifiable, Sendable {
    public let id: UUID
    public var supplementID: Supplement.ID
    /// Start of the day, in the user's calendar.
    public var day = Date()
}

/// Daily targets. There's a single row, always with `NutritionTarget.singletonID`; until the user
/// edits them there may be no row at all, so read it with `NutritionTarget.current(_:)`.
@Table("nutritionTargets")
public struct NutritionTarget: Hashable, Identifiable, Sendable {
    public static let singletonID = UUID(uuidString: "00000000-0000-0000-0000-000000000002")!

    public let id: UUID
    public var trainingKcal = 2800.0
    public var restKcal = 2500.0
    public var proteinG = 160.0
    public var carbsG = 300.0
    public var fatG = 80.0
}

extension NutritionTarget {
    /// The saved targets, or the defaults when none were saved yet.
    public static func current(_ db: Database) throws -> NutritionTarget {
        try find(singletonID).fetchOne(db) ?? NutritionTarget(id: singletonID)
    }
}

// MARK: - Values

public struct MealKind: Hashable, QueryBindable, RawRepresentable, Sendable {
    public var rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }

    public static let breakfast = Self(rawValue: "breakfast")
    public static let lunch = Self(rawValue: "lunch")
    public static let dinner = Self(rawValue: "dinner")
    public static let snack = Self(rawValue: "snack")

    /// In the order the day lists them.
    public static let all: [Self] = [.breakfast, .lunch, .dinner, .snack]

    public var title: String {
        switch self {
        case .breakfast: "Breakfast"
        case .lunch: "Lunch"
        case .dinner: "Dinner"
        case .snack: "Snacks"
        default: rawValue.capitalized
        }
    }
}

public struct SupplementTiming: Hashable, QueryBindable, RawRepresentable, Sendable {
    public var rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }

    public static let morning = Self(rawValue: "morning")
    public static let withMeal = Self(rawValue: "withMeal")
    public static let preWorkout = Self(rawValue: "preWorkout")
    public static let postWorkout = Self(rawValue: "postWorkout")
    public static let evening = Self(rawValue: "evening")

    /// In the order the checklist lists them.
    public static let all: [Self] = [.morning, .withMeal, .preWorkout, .postWorkout, .evening]

    public var title: String {
        switch self {
        case .morning: "Morning"
        case .withMeal: "With a meal"
        case .preWorkout: "Pre-workout"
        case .postWorkout: "Post-workout"
        case .evening: "Evening"
        default: rawValue.capitalized
        }
    }

    /// Position in `all`; unknown values sort last.
    public var order: Int { Self.all.firstIndex(of: self) ?? Self.all.count }
}
