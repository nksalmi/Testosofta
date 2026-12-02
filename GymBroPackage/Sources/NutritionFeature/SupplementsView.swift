import ComposableArchitecture
import Database
import DesignSystem
import SwiftUI

/// The supplements page of the Nutrition tab: today's checklist grouped by when each is taken.
/// The scroll view and title belong to `NutritionView`.
struct SupplementsView: View {
    @Bindable var store: StoreOf<Supplements>

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if store.checklist.rows.isEmpty {
                Text("Add the supplements you take. Tick them off each day, and track how many doses are left.")
                    .font(.gym(14, .medium))
                    .foregroundStyle(GymColor.textSecondary)
            } else {
                progressCard
                if !store.checklist.lowStock.isEmpty {
                    lowStockCard
                }
                ForEach(store.checklist.timings, id: \.self) { timing in
                    timingCard(timing)
                }
            }
            Button("Add supplement") { store.send(.addButtonTapped) }
                .buttonStyle(.ghost)
        }
        .task { await store.send(.task).finish() }
        .sheet(item: $store.scope(state: \.edit, action: \.edit)) { SupplementEditView(store: $0) }
    }

    private var progressCard: some View {
        let taken = store.checklist.takenCount
        let total = store.checklist.rows.count
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                StatValue("\(taken)", unit: "of \(total) taken", size: 30)
                Spacer()
            }
            MacroBar(value: Double(taken), target: Double(total), tint: GymColor.sage)
        }
        .softCard(padding: 18, radius: 22)
        .accessibilityElement(children: .combine)
    }

    private var lowStockCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Running low").font(.gym(14.5, .bold)).foregroundStyle(GymColor.warn)
            ForEach(store.checklist.lowStock) { row in
                Text("\(row.supplement.name): \(doses(row.supplement.servingsLeft)) left")
                    .font(.gym(13, .medium))
                    .foregroundStyle(GymColor.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .softCard(padding: 16, radius: 20, border: GymColor.warn)
    }

    private func timingCard(_ timing: SupplementTiming) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Kicker(timing.title, size: 11, spacing: 2)
            ForEach(store.checklist.rows(for: timing)) { row in
                supplementRow(row)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .softCard(padding: 18, radius: 22)
    }

    private func supplementRow(_ row: SupplementRow) -> some View {
        HStack(spacing: 12) {
            Button {
                store.send(.toggleTapped(id: row.id))
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: row.isTaken ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 24))
                        .foregroundStyle(row.isTaken ? GymColor.sage : GymColor.textTertiary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.supplement.name)
                            .font(.gym(15, .bold))
                            .foregroundStyle(GymColor.text)
                            .strikethrough(row.isTaken, color: GymColor.textTertiary)
                        if let detail = detail(row) {
                            Text(detail)
                                .font(.gym(12.5, .medium))
                                .foregroundStyle(row.isRunningLow ? GymColor.warn : GymColor.textSecondary)
                        }
                    }
                    Spacer()
                }
                .contentShape(.rect)
            }
            .buttonStyle(.pressable(scale: 0.98))
            .accessibilityLabel(row.supplement.name)
            .accessibilityValue(row.isTaken ? "Taken" : "Not taken")
            Button {
                store.send(.editButtonTapped(id: row.id))
            } label: {
                Image(systemName: "pencil").font(.system(size: 14))
            }
            .foregroundStyle(GymColor.textTertiary)
            .accessibilityLabel("Edit \(row.supplement.name)")
        }
        .padding(.top, 12)
    }

    private func detail(_ row: SupplementRow) -> String? {
        var parts: [String] = []
        if !row.supplement.dose.isEmpty { parts.append(row.supplement.dose) }
        if row.supplement.containerServings > 0 { parts.append("\(doses(row.supplement.servingsLeft)) left") }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private func doses(_ count: Int) -> String {
        count == 1 ? "1 dose" : "\(count) doses"
    }
}
