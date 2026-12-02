import ComposableArchitecture
import Database
import DesignSystem
import SwiftUI

/// The Nutrition tab's root: a switch between the food log and the supplement checklist.
public struct NutritionView: View {
    @Bindable var store: StoreOf<Nutrition>

    public init(store: StoreOf<Nutrition>) {
        self.store = store
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                SegToggle(
                    [(Nutrition.Page.food, "Food"), (.supplements, "Supplements")],
                    selection: $store.page.sending(\.pageSelected),
                    fontSize: 13
                )
                switch store.page {
                case .food:
                    FoodLogView(store: store.scope(state: \.food, action: \.food))
                case .supplements:
                    SupplementsView(store: store.scope(state: \.supplements, action: \.supplements))
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .gymScreen("Nutrition", subtitle: subtitle)
    }

    private var subtitle: String {
        switch store.page {
        case .food:
            "\(store.food.summary.total.kcal.wholeNumber) kcal"
        case .supplements:
            "\(store.supplements.checklist.takenCount) of \(store.supplements.checklist.rows.count) taken"
        }
    }
}

#Preview {
    // swiftlint:disable:next force_try
    let _ = prepareDependencies { try! $0.bootstrapDatabase() }
    NavigationStack {
        NutritionView(store: Store(initialState: Nutrition.State()) { Nutrition() })
    }
}
