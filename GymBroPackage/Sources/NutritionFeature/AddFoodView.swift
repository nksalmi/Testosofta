import ComposableArchitecture
import Database
import DesignSystem
import SwiftUI

/// Sheet for logging a food: pick a saved one, or enter a new one.
struct AddFoodView: View {
    @Bindable var store: StoreOf<AddFood>

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                SheetTitle("Add to \(store.meal.title)")
                    .padding(.top, 12)
                SegToggle(
                    [(AddFood.Mode.saved, "Saved foods"), (.new, "New food")],
                    selection: $store.mode,
                    fontSize: 13
                )
                Stepper(value: $store.servings, in: 0.25...20, step: 0.25) {
                    Text("Servings: \(store.servings.oneDecimal)")
                        .font(.gym(15, .semibold))
                        .foregroundStyle(GymColor.text)
                }
                switch store.mode {
                case .saved: savedFoods
                case .new: newFood
                }
            }
            .padding(20)
        }
        .gymBackground()
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .task { await store.send(.task).finish() }
    }

    // MARK: Saved

    @ViewBuilder private var savedFoods: some View {
        if store.library.foods.isEmpty {
            Text("Nothing saved yet. Add a food under New food and it will show up here next time.")
                .font(.gym(14, .medium))
                .foregroundStyle(GymColor.textSecondary)
        } else {
            SearchField("Search foods", text: $store.searchText)
            if store.foods.isEmpty {
                Text("No saved food matches.")
                    .font(.gym(14, .medium))
                    .foregroundStyle(GymColor.textSecondary)
            }
            ForEach(store.foods) { food in
                Button {
                    store.send(.foodTapped(id: food.id))
                } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(food.name).font(.gym(15, .bold)).foregroundStyle(GymColor.text)
                            Text(summary(of: food))
                                .font(.gym(12.5, .medium))
                                .foregroundStyle(GymColor.textSecondary)
                        }
                        Spacer()
                        Image(systemName: "plus").foregroundStyle(GymColor.textTertiary)
                    }
                    .softCard(padding: 14, radius: 18)
                }
                .buttonStyle(.pressable(scale: 0.98))
            }
        }
    }

    private func summary(of food: Food) -> String {
        "\(food.servingLabel) · \(food.kcal.wholeNumber) kcal · P \(food.proteinG.wholeNumber) g"
    }

    // MARK: New

    private var newFood: some View {
        VStack(alignment: .leading, spacing: 4) {
            TextField("Name", text: $store.name)
                .font(.gym(16, .bold))
                .padding(.vertical, 6)
            TextField("Serving, e.g. 100 g or 1 scoop", text: $store.servingLabel)
                .font(.gym(15, .medium))
                .padding(.vertical, 6)
            Kicker("Per serving", size: 11, spacing: 2)
                .padding(.top, 10)
            NumberFieldRow(title: "Calories", value: $store.kcal, unit: "kcal")
            NumberFieldRow(title: "Protein", value: $store.proteinG, unit: "g")
            NumberFieldRow(title: "Carbs", value: $store.carbsG, unit: "g")
            NumberFieldRow(title: "Fat", value: $store.fatG, unit: "g")
            Button("Save and log") { store.send(.saveNewButtonTapped) }
                .buttonStyle(.primary)
                .disabled(!store.canSave)
                .padding(.top, 14)
        }
    }
}

#Preview {
    // swiftlint:disable:next force_try
    let _ = prepareDependencies { try! $0.bootstrapDatabase() }
    Color.clear.sheet(isPresented: .constant(true)) {
        AddFoodView(store: Store(initialState: AddFood.State(meal: .lunch, day: Date())) { AddFood() })
    }
}
