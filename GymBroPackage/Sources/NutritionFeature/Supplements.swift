import ComposableArchitecture
import Database
import Foundation
import SQLiteData

/// Today's supplement checklist, with stock counts so a container never runs out unnoticed. Read
/// from the database (see `SupplementChecklist`) and kept up to date as supplements change.
@Reducer
public struct Supplements {
    @ObservableState
    public struct State: Equatable {
        @ObservationStateIgnored
        @Fetch public var checklist = SupplementChecklist()
        @Presents public var edit: SupplementEdit.State?

        public init() {}
    }

    public enum Action {
        case addButtonTapped
        case edit(PresentationAction<SupplementEdit.Action>)
        case editButtonTapped(id: Supplement.ID)
        case task
        case toggleTapped(id: Supplement.ID)
    }

    @Dependency(\.calendar) var calendar
    @Dependency(\.date.now) var now
    @Dependency(\.defaultDatabase) var database
    @Dependency(\.uuid) var uuid

    public init() {}

    public var body: some Reducer<State, Action> {
        Reduce { state, action in
            switch action {
            case .addButtonTapped:
                state.edit = SupplementEdit.State()
                return .none
            case .edit:
                return .none
            case let .editButtonTapped(id):
                state.edit = SupplementEdit.State(id: id)
                return .none
            case .task:
                let today = calendar.startOfDay(for: now)
                return .run { [checklist = state.$checklist, calendar] _ in
                    await withErrorReporting {
                        try await checklist.load(SupplementChecklist.Request(day: today, calendar: calendar)).task
                    }
                }
            case let .toggleTapped(id):
                guard let row = state.checklist.rows.first(where: { $0.id == id }) else { return .none }
                let today = calendar.startOfDay(for: now)
                let taken = !row.isTaken
                let logID = uuid()
                return .run { [database] _ in
                    await withErrorReporting {
                        try await database.write { db in
                            try Supplement.setTaken(db, id: id, taken: taken, day: today, logID: logID)
                        }
                    }
                }
            }
        }
        .ifLet(\.$edit, action: \.edit) {
            SupplementEdit()
        }
    }
}
