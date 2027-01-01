import KBJUCore
import SwiftUI

/// Вес за последние 3 месяца и подсказка по цели.
struct WeightCard: View {
    private let dependencies: Dependencies
    @State private var store: WeightStore
    @State private var isAdding = false

    init(_ dependencies: Dependencies) {
        self.dependencies = dependencies
        _store = State(initialValue: WeightStore(dependencies))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            if let error = store.loadError {
                Label(error, systemImage: "exclamationmark.circle")
            } else {
                if let trend = store.trend {
                    WeightChart(trend: trend, days: store.chartDays)
                }
                advice
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
        .onAppear(perform: store.load)
        .sheet(isPresented: $isAdding) { WeightForm(store) }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Вес")
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                if let trend = store.trend {
                    Text("\(trend.latest.kg.shortText) кг")
                        .font(.system(.title, design: .rounded, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(Theme.ink)
                    Text(trend.changeText ?? trend.latest.dayKey.title)
                        .font(.subheadline)
                        .foregroundStyle(Theme.inkSoft)
                } else {
                    Text("За 3 месяца взвешиваний нет")
                        .font(.subheadline)
                        .foregroundStyle(Theme.inkSoft)
                }
            }
            Spacer()
            Button("Записать вес", systemImage: "plus") { isAdding = true }
                .labelStyle(.iconOnly)
                .buttonStyle(.bordered)
                .buttonBorderShape(.circle)
                .controlSize(.large)
        }
    }

    @ViewBuilder private var advice: some View {
        Text(store.advice.text())
            .font(.subheadline)
            .foregroundStyle(Theme.ink)
        if let kcal = store.suggestedKcal {
            // Цель меняет только пользователь: откроется форма, сохранить её надо самому.
            NavigationLink("Изменить цель на \(kcal.wholeText) ккал") {
                GoalView(dependencies, suggestedKcal: kcal)
            }
            .font(.subheadline.weight(.semibold))
            // Меньше 44 пунктов пальцем не попасть.
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
    }
}
