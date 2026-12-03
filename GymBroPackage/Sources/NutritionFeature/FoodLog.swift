import ComposableArchitecture
import Database
import Foundation
import SQLiteData

/// One day of eating: totals against the targets, and the meals with their foods. Read from the
/// database (see `NutritionDay`) and kept up to date as entries change.
@Reducer
public struct FoodLog {
    @ObservableState
    public struct State: Equatable {
        @Presents public var addFood: AddFood.State?
        /// Start of the day shown; `nil` until the tab first appears.
        public var date: Date?
        @ObservationStateIgnored
        @Fetch public var summary = NutritionDay()
        @Presents public var targets: TargetsEdit.State?

        public init() {}
    }

    public enum Action {
        case addFood(PresentationAction<AddFood.Action>)
        case addFoodButtonTapped(MealKind)
        case deleteEntryTapped(id: MealEntry.ID)
        case nextDayTapped
        case previousDayTapped
        case targets(PresentationAction<TargetsEdit.Action>)
        case targetsButtonTapped
        case task
        case todayTapped
    }

    private enum CancelID { case load }

    @Dependency(\.calendar) var calendar
    @Dependency(\.date.now) var now
    @Dependency(\.defaultDatabase) var database

    public init() {}

    public var body: some Reducer<State, Action> {
        Reduce { state, action in
            switch action {
            case .addFood, .targets:
                return .none
            case let .addFoodButtonTapped(meal):
                state.addFood = AddFood.State(meal: meal, day: state.date ?? calendar.startOfDay(for: now))
                return .none
            case let .deleteEntryTapped(id):
                return .run { [database] _ in
                    await withErrorReporting {
                        try await database.write { db in
                            try MealEntry.find(id).delete().execute(db)
                        }
                    }
                }
            case .nextDayTapped:
                let today = calendar.startOfDay(for: now)
                let next = calendar.day(byAdding: 1, to: state.date ?? today)
                guard next <= today else { return .none }
                state.date = next
                return load(&state)
            case .previousDayTapped:
                state.date = calendar.day(byAdding: -1, to: state.date ?? calendar.startOfDay(for: now))
                return load(&state)
            case .targetsButtonTapped:
                state.targets = TargetsEdit.State()
                return .none
            case .task:
                if state.date == nil { state.date = calendar.startOfDay(for: now) }
                return load(&state)
            case .todayTapped:
                state.date = calendar.startOfDay(for: now)
                return load(&state)
            }
        }
        .ifLet(\.$addFood, action: \.addFood) {
            AddFood()
        }
        .ifLet(\.$targets, action: \.targets) {
            TargetsEdit()
        }
    }

    /// Starts reading the shown day, replacing the subscription for the previous one.
    private func load(_ state: inout State) -> Effect<Action> {
        let day = state.date ?? calendar.startOfDay(for: now)
        return .run { [summary = state.$summary, calendar] _ in
            await withErrorReporting {
                try await summary.load(NutritionDay.Request(day: day, calendar: calendar)).task
            }
        }
        .cancellable(id: CancelID.load, cancelInFlight: true)
    }
}
