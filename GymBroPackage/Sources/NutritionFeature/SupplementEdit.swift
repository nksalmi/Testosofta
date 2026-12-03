import ComposableArchitecture
import Database
import Foundation
import SQLiteData

/// Adds a supplement or edits one: name, dose, when it's taken, how much is in the container and
/// the macros one dose adds (for protein powder and the like).
@Reducer
public struct SupplementEdit {
    @ObservableState
    public struct State: Equatable {
        public var draft: Supplement
        /// The supplement being edited; `nil` when adding a new one.
        public let existingID: Supplement.ID?

        public init(id: Supplement.ID? = nil) {
            existingID = id
            draft = Supplement(id: id ?? UUID())
        }

        public var canSave: Bool {
            !draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    public enum Action: BindableAction {
        case binding(BindingAction<State>)
        case deleteButtonTapped
        case loaded(Supplement)
        case saveButtonTapped
        case task
        case timingTapped(SupplementTiming)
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
            case .deleteButtonTapped:
                guard let id = state.existingID else { return .none }
                return .run { [database, dismiss] _ in
                    await withErrorReporting {
                        try await database.write { db in
                            try Supplement.find(id).delete().execute(db)
                        }
                    }
                    await dismiss()
                }
            case let .loaded(supplement):
                state.draft = supplement
                return .none
            case .saveButtonTapped:
                guard state.canSave else { return .none }
                var supplement = state.draft
                supplement.name = supplement.name.trimmingCharacters(in: .whitespacesAndNewlines)
                supplement.dose = supplement.dose.trimmingCharacters(in: .whitespacesAndNewlines)
                supplement.containerServings = max(0, supplement.containerServings)
                supplement.kcal = max(0, supplement.kcal)
                supplement.proteinG = max(0, supplement.proteinG)
                supplement.carbsG = max(0, supplement.carbsG)
                supplement.fatG = max(0, supplement.fatG)
                if state.existingID == nil, supplement.containerServings > 0, supplement.servingsLeft == 0 {
                    // A new, full container.
                    supplement.servingsLeft = supplement.containerServings
                }
                supplement.servingsLeft = min(max(0, supplement.servingsLeft), supplement.containerServings)
                return .run { [supplement, database, dismiss] _ in
                    await withErrorReporting {
                        try await database.write { db in
                            try Supplement.upsert { Supplement.Draft(supplement) }.execute(db)
                        }
                    }
                    await dismiss()
                }
            case .task:
                guard let id = state.existingID else { return .none }
                return .run { [database] send in
                    let supplement = await withErrorReporting {
                        try await database.read { db in try Supplement.find(id).fetchOne(db) }
                    }
                    if let supplement {
                        await send(.loaded(supplement))
                    }
                }
            case let .timingTapped(timing):
                state.draft.timing = timing
                return .none
            }
        }
    }
}
