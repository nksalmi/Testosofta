import ComposableArchitecture
import Database
import SQLiteData

/// Edits the daily calorie and macro targets.
@Reducer
public struct TargetsEdit {
    @ObservableState
    public struct State: Equatable {
        public var targets = NutritionTarget(id: NutritionTarget.singletonID)

        public init() {}
    }

    public enum Action: BindableAction {
        case binding(BindingAction<State>)
        case loaded(NutritionTarget)
        case saveButtonTapped
        case task
    }

    @Dependency(\.defaultDatabase) var database
    @Dependency(\.dismiss) var dismiss

    public init() {}

    public var body: some Reducer<State, Action> {
        BindingReducer()
        Reduce { state, action in
            switch action {
            case .binding:
                return .none
            case let .loaded(targets):
                state.targets = targets
                return .none
            case .saveButtonTapped:
                var targets = state.targets
                targets.trainingKcal = max(0, targets.trainingKcal)
                targets.restKcal = max(0, targets.restKcal)
                targets.proteinG = max(0, targets.proteinG)
                targets.carbsG = max(0, targets.carbsG)
                targets.fatG = max(0, targets.fatG)
                return .run { [targets, database, dismiss] _ in
                    await withErrorReporting {
                        try await database.write { db in
                            try NutritionTarget.upsert { NutritionTarget.Draft(targets) }.execute(db)
                        }
                    }
                    await dismiss()
                }
            case .task:
                return .run { [database] send in
                    let targets = await withErrorReporting {
                        try await database.read { db in try NutritionTarget.current(db) }
                    }
                    if let targets {
                        await send(.loaded(targets))
                    }
                }
            }
        }
    }
}
