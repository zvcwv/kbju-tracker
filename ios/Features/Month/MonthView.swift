import KBJUCore
import SwiftUI

struct MonthView: View {
    private let dependencies: Dependencies
    @State private var store: MonthStore
    @Namespace private var space
    @Environment(\.scenePhase) private var scenePhase

    init(_ dependencies: Dependencies) {
        self.dependencies = dependencies
        _store = State(initialValue: MonthStore(dependencies))
    }

    var body: some View {
        NavigationStack {
            content
                .background(Theme.background)
                .navigationTitle("Месяц")
                // Заголовок свой, с движением. Имя выше нужно кнопке «Назад».
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: DayKey.self) { day in
                    TodayView(dependencies, day: day == dependencies.today ? nil : day)
                        .zoomTransition(from: day, in: space)
                }
                .onAppear(perform: store.load)
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active { store.load() }
                }
        }
    }

    @ViewBuilder private var content: some View {
        switch store.state {
        case .loading:
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .loaded(let summary):
            ScrollView {
                VStack(spacing: Theme.spacing) {
                    ScreenTitle("Месяц")
                    calendar(summary)
                    totals(summary)
                    WeightCard(dependencies)
                }
                .padding(.horizontal, Theme.spacing)
                .padding(.top, 8)
                .padding(.bottom, Theme.spacing)
            }
        case .failed(let message):
            ContentUnavailableView {
                Label("Не удалось прочитать месяц", systemImage: "exclamationmark.triangle")
            } description: {
                Text(message)
            } actions: {
                Button("Попробовать ещё раз", action: store.load)
                    .buttonStyle(.borderedProminent)
            }
        }
    }

    private func calendar(_ summary: MonthSummary) -> some View {
        VStack(spacing: 16) {
            HStack {
                arrow("Предыдущий месяц", "chevron.left", store.showPrevious)
                Spacer()
                KineticText(summary.month.title)
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                arrow("Следующий месяц", "chevron.right", store.showNext)
                    .disabled(!store.canShowNext)
            }
            CalendarGrid(summary: summary, today: store.today, canOpen: store.canOpen, space: space)
        }
        .card()
    }

    private func arrow(
        _ title: String, _ icon: String, _ action: @escaping () -> Void
    ) -> some View {
        Button(title, systemImage: icon, action: action)
            .labelStyle(.iconOnly)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(.rect)
    }

    private func totals(_ summary: MonthSummary) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("В среднем за день")
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            if let kcal = summary.averageKcal, let protein = summary.averageProteinG {
                row("Ккал", kcal.wholeText)
                row("Белок", "\(protein.wholeText) г")
            } else {
                Text("Посчитаем, когда закончится первый день с записями")
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSoft)
            }
            Divider()
            row("Дней с записями", "\(summary.daysLogged)")
            row("Дней в цели", "\(summary.daysOnGoal)")
            Text("День в цели: ккал и белка не меньше цели. Сегодня в среднее не входит.")
                .font(.footnote)
                .foregroundStyle(Theme.inkSoft)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(Theme.inkSoft)
            Spacer()
            Text(value)
                .font(.system(.body, design: .rounded, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
                .rollingDigits(value)
        }
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
    #Preview("60 дней") {
        if let dependencies = try? Demo.month.dependencies() { MonthView(dependencies) }
    }

    #Preview("Пусто") {
        if let dependencies = try? Demo.empty.dependencies() { MonthView(dependencies) }
    }
#endif
