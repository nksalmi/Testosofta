import ComposableArchitecture

/// The Nutrition tab: the day's food log and the supplement checklist, one page at a time.
@Reducer
public struct Nutrition {
    @ObservableState
    public struct State: Equatable {
        public var food = FoodLog.State()
        public var page: Page = .food
        public var supplements = Supplements.State()

        public init() {}
    }

    public enum Page: Hashable, Sendable {
        case food, supplements
    }

    public enum Action {
        case food(FoodLog.Action)
        case pageSelected(Page)
        case supplements(Supplements.Action)
    }

    public init() {}

    public var body: some Reducer<State, Action> {
        Scope(state: \.food, action: \.food) { FoodLog() }
        Scope(state: \.supplements, action: \.supplements) { Supplements() }
        Reduce { state, action in
            switch action {
            case let .pageSelected(page):
                state.page = page
                return .none
            case .food, .supplements:
                return .none
            }
        }
    }
}
