import ComposableArchitecture
import Database
import DesignSystem
import SwiftUI

/// The food page of the Nutrition tab: the day's totals against the targets, then each meal.
/// The scroll view and title belong to `NutritionView`.
struct FoodLogView: View {
    @Bindable var store: StoreOf<FoodLog>

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            dayHeader
            totalsCard
            if store.summary.weekKcal.contains(where: { $0 > 0 }) {
                weekCard
            }
            ForEach(MealKind.all, id: \.self) { meal in
                mealCard(meal)
            }
        }
        .task { await store.send(.task).finish() }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Targets", systemImage: "target") { store.send(.targetsButtonTapped) }
            }
        }
        .sheet(item: $store.scope(state: \.addFood, action: \.addFood)) { AddFoodView(store: $0) }
        .sheet(item: $store.scope(state: \.targets, action: \.targets)) { TargetsEditView(store: $0) }
    }

    // MARK: Day

    private var shownDay: Date { store.date ?? store.summary.day }

    private var isToday: Bool { Calendar.current.isDateInToday(shownDay) }

    private var dayHeader: some View {
        HStack {
            Button {
                store.send(.previousDayTapped)
            } label: {
                Image(systemName: "chevron.left").frame(width: 36, height: 36)
            }
            .accessibilityLabel("Previous day")
            Spacer()
            Button {
                store.send(.todayTapped)
            } label: {
                VStack(spacing: 2) {
                    Text(isToday ? "Today" : shownDay.formatted(.dateTime.weekday(.wide)))
                        .font(.gym(16, .bold))
                        .foregroundStyle(GymColor.text)
                    Text(shownDay.formatted(.dateTime.day().month(.wide)))
                        .font(.gym(12.5, .medium))
                        .foregroundStyle(GymColor.textSecondary)
                    Text(store.summary.isTrainingDay ? "Training day" : "Rest day")
                        .font(.gym(11.5, .semibold))
                        .foregroundStyle(store.summary.isTrainingDay ? GymColor.accent : GymColor.textTertiary)
                }
            }
            .buttonStyle(.pressable)
            Spacer()
            Button {
                store.send(.nextDayTapped)
            } label: {
                Image(systemName: "chevron.right").frame(width: 36, height: 36)
            }
            .disabled(isToday)
            .accessibilityLabel("Next day")
        }
        .foregroundStyle(GymColor.text)
    }

    // MARK: Totals

    private var totalsCard: some View {
        let total = store.summary.total
        let targets = store.summary.targets
        let kcalTarget = store.summary.kcalTarget
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                StatValue(total.kcal.wholeNumber, unit: "kcal", size: 34)
                Spacer()
                Text("of \(kcalTarget.wholeNumber)")
                    .font(.gym(14, .semibold))
                    .foregroundStyle(GymColor.textSecondary)
            }
            MacroBar(value: total.kcal, target: kcalTarget)
            HStack(alignment: .top, spacing: 14) {
                macro("Protein", value: total.proteinG, target: targets.proteinG, tint: GymColor.sage)
                macro("Carbs", value: total.carbsG, target: targets.carbsG, tint: GymColor.info)
                macro("Fat", value: total.fatG, target: targets.fatG, tint: GymColor.brass)
            }
            if store.summary.supplementMacros.kcal > 0 {
                Text("Includes \(store.summary.supplementMacros.kcal.wholeNumber) kcal from supplements")
                    .font(.gym(12, .medium))
                    .foregroundStyle(GymColor.textTertiary)
            }
        }
        .softCard(padding: 18, radius: 22)
        .accessibilityElement(children: .combine)
    }

    private func macro(_ title: String, value: Double, target: Double, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Kicker(title, size: 11, spacing: 2)
            Text("\(value.wholeNumber) / \(target.wholeNumber) g")
                .font(.gym(13, .semibold))
                .foregroundStyle(GymColor.text)
            MacroBar(value: value, target: target, tint: tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var weekCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Kicker("Last 7 days", size: 11, spacing: 2)
            Sparkline(store.summary.weekKcal, showsRange: false)
                .frame(height: 44)
        }
        .softCard(padding: 18, radius: 22)
    }

    // MARK: Meals

    private func mealCard(_ meal: MealKind) -> some View {
        let entries = store.summary.entries(for: meal)
        let kcal = entries.reduce(0) { $0 + $1.macros.kcal }
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(meal.title).font(.gym(15.5, .bold)).foregroundStyle(GymColor.text)
                Spacer()
                if !entries.isEmpty {
                    Text("\(kcal.wholeNumber) kcal")
                        .font(.gym(13, .semibold))
                        .foregroundStyle(GymColor.textSecondary)
                }
                Button {
                    store.send(.addFoodButtonTapped(meal))
                } label: {
                    Image(systemName: "plus.circle.fill").font(.system(size: 24))
                }
                .foregroundStyle(GymColor.text)
                .padding(.leading, 8)
                .accessibilityLabel("Add food to \(meal.title)")
            }
            ForEach(entries) { entry in
                entryRow(entry)
            }
        }
        .softCard(padding: 18, radius: 22)
    }

    private func entryRow(_ entry: LoggedFood) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.name).font(.gym(14.5, .semibold)).foregroundStyle(GymColor.text)
                Text(detail(entry)).font(.gym(12, .medium)).foregroundStyle(GymColor.textSecondary)
            }
            Spacer()
            Text("\(entry.macros.kcal.wholeNumber) kcal")
                .font(.gym(14, .bold))
                .foregroundStyle(GymColor.text)
            Button {
                store.send(.deleteEntryTapped(id: entry.id))
            } label: {
                Image(systemName: "trash").font(.system(size: 14))
            }
            .foregroundStyle(GymColor.textTertiary)
            .accessibilityLabel("Delete \(entry.name)")
        }
        .padding(.top, 12)
    }

    private func detail(_ entry: LoggedFood) -> String {
        let amount = entry.servings == 1 ? entry.servingLabel : "\(entry.servings.oneDecimal) × \(entry.servingLabel)"
        let macros = entry.macros
        let split = "P \(macros.proteinG.wholeNumber)  C \(macros.carbsG.wholeNumber)  F \(macros.fatG.wholeNumber)"
        return "\(amount) · \(split)"
    }
}
