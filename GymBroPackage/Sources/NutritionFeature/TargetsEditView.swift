import ComposableArchitecture
import Database
import DesignSystem
import SwiftUI

/// Sheet for the daily calorie and macro targets.
struct TargetsEditView: View {
    @Bindable var store: StoreOf<TargetsEdit>

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                SheetTitle("Daily targets", subtitle: "Calories change with the day, macros stay the same.")
                    .padding(.top, 12)
                    .padding(.bottom, 14)
                Kicker("Calories", size: 11, spacing: 2)
                NumberFieldRow(title: "Training day", value: $store.targets.trainingKcal, unit: "kcal")
                NumberFieldRow(title: "Rest day", value: $store.targets.restKcal, unit: "kcal")
                Kicker("Macros", size: 11, spacing: 2)
                    .padding(.top, 10)
                NumberFieldRow(title: "Protein", value: $store.targets.proteinG, unit: "g")
                NumberFieldRow(title: "Carbs", value: $store.targets.carbsG, unit: "g")
                NumberFieldRow(title: "Fat", value: $store.targets.fatG, unit: "g")
                Button("Save") { store.send(.saveButtonTapped) }
                    .buttonStyle(.primary)
                    .padding(.top, 14)
            }
            .padding(20)
        }
        .gymBackground()
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .task { await store.send(.task).finish() }
    }
}

#Preview {
    // swiftlint:disable:next force_try
    let _ = prepareDependencies { try! $0.bootstrapDatabase() }
    Color.clear.sheet(isPresented: .constant(true)) {
        TargetsEditView(store: Store(initialState: TargetsEdit.State()) { TargetsEdit() })
    }
}
