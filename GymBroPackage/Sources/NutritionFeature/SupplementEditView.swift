import ComposableArchitecture
import Database
import DesignSystem
import SwiftUI

/// Sheet for adding or editing a supplement.
struct SupplementEditView: View {
    @Bindable var store: StoreOf<SupplementEdit>

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                SheetTitle(store.existingID == nil ? "New supplement" : "Edit supplement")
                    .padding(.top, 12)
                    .padding(.bottom, 10)
                TextField("Name", text: $store.draft.name)
                    .font(.gym(16, .bold))
                    .padding(.vertical, 6)
                TextField("Dose, e.g. 5 g or 2 capsules", text: $store.draft.dose)
                    .font(.gym(15, .medium))
                    .padding(.vertical, 6)

                Kicker("When", size: 11, spacing: 2)
                    .padding(.top, 10)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(SupplementTiming.all, id: \.self) { timing in
                            Pill(timing.title, selected: store.draft.timing == timing) {
                                store.send(.timingTapped(timing))
                            }
                        }
                    }
                }
                .padding(.vertical, 4)

                Kicker("Stock", size: 11, spacing: 2)
                    .padding(.top, 10)
                IntFieldRow(title: "Doses in a container", value: $store.draft.containerServings, unit: "doses")
                if store.existingID != nil, store.draft.containerServings > 0 {
                    IntFieldRow(title: "Doses left", value: $store.draft.servingsLeft, unit: "doses")
                }
                Text("Leave at 0 if you don't want to track stock.")
                    .font(.gym(12, .medium))
                    .foregroundStyle(GymColor.textTertiary)

                Kicker("Counts towards macros, per dose", size: 11, spacing: 2)
                    .padding(.top, 10)
                NumberFieldRow(title: "Calories", value: $store.draft.kcal, unit: "kcal")
                NumberFieldRow(title: "Protein", value: $store.draft.proteinG, unit: "g")
                NumberFieldRow(title: "Carbs", value: $store.draft.carbsG, unit: "g")
                NumberFieldRow(title: "Fat", value: $store.draft.fatG, unit: "g")

                Button("Save") { store.send(.saveButtonTapped) }
                    .buttonStyle(.primary)
                    .disabled(!store.canSave)
                    .padding(.top, 14)
                if store.existingID != nil {
                    Button("Delete", role: .destructive) { store.send(.deleteButtonTapped) }
                        .buttonStyle(.ghost)
                        .padding(.top, 8)
                }
            }
            .padding(20)
        }
        .gymBackground()
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .task { await store.send(.task).finish() }
    }
}

#Preview {
    // swiftlint:disable:next force_try
    let _ = prepareDependencies { try! $0.bootstrapDatabase() }
    Color.clear.sheet(isPresented: .constant(true)) {
        SupplementEditView(store: Store(initialState: SupplementEdit.State()) { SupplementEdit() })
    }
}
