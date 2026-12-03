import ComposableArchitecture
import Database
import Foundation
import SQLiteData

/// Logs a food to a meal: tap a saved food (one tap for the usual meal), or type a new one in,
/// which is saved for next time.
@Reducer
public struct AddFood {
    @ObservableState
    public struct State: Equatable {
        public var carbsG = 0.0
        /// Start of the day the food is logged on.
        public var day: Date
        public var fatG = 0.0
        public var kcal = 0.0
        @ObservationStateIgnored
        @Fetch public var library = FoodLibrary()
        public var meal: MealKind
        public var mode: Mode = .saved
        public var name = ""
        public var proteinG = 0.0
        public var searchText = ""
        public var servingLabel = "1 serving"
        public var servings = 1.0

        public init(meal: MealKind, day: Date) {
            self.meal = meal
            self.day = day
        }

        /// Saved foods matching the search.
        public var foods: [Food] {
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !query.isEmpty else { return library.foods }
            return library.foods.filter { $0.name.localizedCaseInsensitiveContains(query) }
        }

        public var canSave: Bool {
            !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    public enum Mode: Hashable, Sendable {
        case saved, new
    }

    public enum Action: BindableAction {
        case binding(BindingAction<State>)
        case foodTapped(id: Food.ID)
        case saveNewButtonTapped
        case task
    }

    @Dependency(\.calendar) var calendar
    @Dependency(\.date.now) var now
    @Dependency(\.defaultDatabase) var database
    @Dependency(\.dismiss) var dismiss
    @Dependency(\.uuid) var uuid

    public init() {}

    public var body: some Reducer<State, Action> {
        BindingReducer()
        Reduce { state, action in
            switch action {
            case .binding:
                return .none
            case let .foodTapped(id):
                let entry = MealEntry(
                    id: uuid(),
                    date: entryDate(on: state.day),
                    meal: state.meal,
                    foodID: id,
                    servings: state.servings
                )
                return .run { [database, dismiss] _ in
                    await withErrorReporting {
                        try await database.write { db in
                            try MealEntry.insert { entry }.execute(db)
                        }
                    }
                    await dismiss()
                }
            case .saveNewButtonTapped:
                let name = state.name.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !name.isEmpty else { return .none }
                let label = state.servingLabel.trimmingCharacters(in: .whitespacesAndNewlines)
                let food = Food(
                    id: uuid(),
                    name: name,
                    servingLabel: label.isEmpty ? "1 serving" : label,
                    kcal: max(0, state.kcal),
                    proteinG: max(0, state.proteinG),
                    carbsG: max(0, state.carbsG),
                    fatG: max(0, state.fatG)
                )
                let entry = MealEntry(
                    id: uuid(),
                    date: entryDate(on: state.day),
                    meal: state.meal,
                    foodID: food.id,
                    servings: state.servings
                )
                return .run { [database, dismiss] _ in
                    await withErrorReporting {
                        try await database.write { db in
                            try Food.insert { food }.execute(db)
                            try MealEntry.insert { entry }.execute(db)
                        }
                    }
                    await dismiss()
                }
            case .task:
                return .run { [library = state.$library] _ in
                    await withErrorReporting {
                        try await library.load(FoodLibrary.Request()).task
                    }
                }
            }
        }
    }

    /// The moment to store: now when logging on today, otherwise midday on that day.
    private func entryDate(on day: Date) -> Date {
        calendar.isDate(day, inSameDayAs: now) ? now : day.addingTimeInterval(12 * 3600)
    }
}
