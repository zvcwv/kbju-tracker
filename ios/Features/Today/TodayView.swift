import KBJUCore
import SwiftUI

/// День дневника: сегодняшний или прошлый, открытый из календаря.
struct TodayView: View {
    private let dependencies: Dependencies
    /// `nil`: сегодня. После полуночи это уже другая дата, поэтому её тут не запоминаем.
    private let day: DayKey?
    @State private var store: TodayStore
    @State private var start: AddStart?
    @State private var isMenuOpen = false
    @State private var isSaved = false
    @Namespace private var space
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverOn
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(_ dependencies: Dependencies, day: DayKey? = nil) {
        self.dependencies = dependencies
        self.day = day
        _store = State(
            initialValue: TodayStore(
                diary: dependencies.diary, history: dependencies.history,
                queue: day == nil ? dependencies.queue : nil,
                // «Ещё 800 ккал» о прошлом дне уже не совет.
                center: day == nil ? .remaining : .eaten,
                day: { day ?? dependencies.today }))
    }

    var body: some View {
        Group {
            switch store.state {
            case .loading:
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .loaded(let summary):
                TodayContent(
                    summary: summary, isToday: day == nil, center: store.center,
                    recent: store.recent,
                    queue: {
                        PendingCard(
                            items: store.pending, text: store.text,
                            title: {
                                $0.title(
                                    now: dependencies.now(), timeZone: dependencies.timeZone())
                            },
                            open: { open(.pending($0)) })
                    },
                    space: space, tapRing: store.tapRing, open: open, delete: delete
                )
                // Пока меню раскрыто, VoiceOver не должен уходить под него.
                .accessibilityHidden(isMenuOpen)
                .overlay { menuBackdrop }
                .overlay(alignment: .bottomTrailing) {
                    AddMenu(isOpen: $isMenuOpen, open: open)
                        .padding(Theme.spacing)
                }
                .overlay(alignment: .bottomLeading) { undoBar }
            case .failed(let message):
                ContentUnavailableView {
                    Label("Не удалось прочитать день", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(message)
                } actions: {
                    Button("Попробовать ещё раз", action: store.load)
                        .buttonStyle(.borderedProminent)
                }
            }
        }
        .background(Theme.background)
        .onAppear(perform: store.load)
        .onChange(of: scenePhase) { _, phase in
            // Приложение открыли утром, а на экране вчерашний день.
            if phase == .active { store.load() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            // Полночь при открытом приложении. Уведомление приходит не в главном потоке.
            Task { @MainActor in store.load() }
        }
        .sheet(item: $start, onDismiss: closed) { start in
            AddFoodView(
                start, dependencies, day: day, saved: landInRings, delete: store.delete
            )
            .zoomTransition(from: isSaved ? ringsID : "", in: space)
        }
        .alert(
            "Не получилось",
            isPresented: Binding(
                get: { store.error != nil }, set: { if !$0 { store.clearError() } })
        ) {
            Button("Понятно") {}
        } message: {
            Text(store.error ?? "")
        }
    }

    /// Строки сдвигаются плавно, а с Reduce Motion сразу встают на место.
    private var change: Animation? { reduceMotion ? nil : Motion.snappy }

    private func delete(_ id: UUID) {
        withAnimation(change) { store.delete(id) }
    }

    private func open(_ start: AddStart) {
        isSaved = false
        if case .pending(let item) = start { dependencies.queue.hold(item.id) }
        self.start = start
    }

    private func closed() {
        store.load()
        dependencies.queue.release()
        Task { await dependencies.queue.run() }
    }

    /// Окно с едой сжимается к кольцам, и они дорастают, не дожидаясь конца перехода.
    private func landInRings() {
        isSaved = true
        Task {
            try? await Task.sleep(for: .milliseconds(350))
            store.load()
        }
    }

    /// Под раскрытым меню экран бледнеет, касание мимо закрывает меню.
    @ViewBuilder private var menuBackdrop: some View {
        if isMenuOpen {
            Theme.background.opacity(0.8)
                .ignoresSafeArea()
                .onTapGesture { withAnimation(change) { isMenuOpen = false } }
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder private var undoBar: some View {
        if let entry = store.deleted, !isMenuOpen {
            HStack(spacing: 12) {
                Text("Удалено: \(entry.name)").lineLimit(1)
                Button("Вернуть") { withAnimation(change) { store.undoDelete() } }
                    .fontWeight(.semibold)
            }
            .padding(.horizontal, 20)
            .frame(minHeight: 52)
            .glassEffect(.regular.interactive())
            .padding(.leading, Theme.spacing)
            .padding(.trailing, 60 + 2 * Theme.spacing)
            .padding(.bottom, 20)
            .task(id: entry.id) {
                AccessibilityNotification.Announcement(
                    "Удалено: \(entry.name). Внизу есть кнопка «Вернуть»"
                ).post()
                // На слух кнопку за 8 секунд не найти: с VoiceOver она остаётся.
                guard !isVoiceOverOn else { return }
                try? await Task.sleep(for: .seconds(8))
                guard !Task.isCancelled else { return }
                withAnimation(change) { store.forgetDeleted() }
            }
        }
    }
}

/// Отсюда кольца узнают записанную еду.
private let ringsID = "rings"

private struct TodayContent<Queue: View>: View {

    let summary: DaySummary
    let isToday: Bool
    let center: RingCenter
    let recent: [FoodSuggestion]
    /// Снимки, которые ждут связи.
    @ViewBuilder let queue: Queue
    /// Записанная еда улетает в кольца.
    let space: Namespace.ID
    let tapRing: () -> Void
    let open: (AddStart) -> Void
    let delete: (UUID) -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.spacing) {
                header
                ringsCard
                queue
                if !recent.isEmpty { recentStrip }
                if summary.entries.isEmpty {
                    empty
                } else {
                    ForEach(summary.meals) { group in
                        MealCard(group: group, open: open, delete: delete)
                    }
                }
            }
            .padding(.horizontal, Theme.spacing)
            .padding(.top, 8)
            // Последняя запись не должна прятаться под кнопкой «+».
            .padding(.bottom, 60 + 2 * Theme.spacing)
        }
    }

    /// Повтор вчерашней еды: касание здесь и «Записать».
    private var recentStrip: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Недавнее")
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 4)
                .accessibilityAddTraits(.isHeader)
            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(recent) { food in
                        Button {
                            open(.food(food))
                        } label: {
                            RecentChip(food: food)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
        }
    }

    private var header: some View {
        ScreenTitle(
            isToday ? "Сегодня" : summary.day.title,
            subtitle: isToday ? summary.day.longTitle : summary.day.weekdayTitle)
    }

    private var ringsCard: some View {
        VStack(spacing: 20) {
            rings
            // Крупный шрифт в одну строку не влезает, тогда подписи встают столбиком.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { legend }
                VStack(alignment: .leading, spacing: 8) { legend }
            }
            // VoiceOver прочитал эти цифры на кольцах.
            .accessibilityHidden(true)
            HStack(alignment: .top, spacing: 20) {
                MacroBar(
                    title: "Углеводы",
                    value:
                        "\(summary.total.carbsG.wholeText) из \(summary.goal.carbsG.wholeText) г",
                    progress: summary.carbsProgress, color: Theme.carbs)
                MacroBar(
                    title: "Жиры",
                    value: "\(summary.total.fatG.wholeText) из \(summary.goal.fatG.wholeText) г",
                    progress: summary.fatProgress, color: Theme.fat)
            }
        }
        .card()
    }

    private var rings: some View {
        let text = center.text(for: summary)
        return Button {
            tapRing()
        } label: {
            DayRings(kcal: summary.kcalProgress, protein: summary.proteinProgress) {
                VStack(spacing: 0) {
                    Text(text.top).font(.subheadline).foregroundStyle(Theme.inkSoft)
                    RollingNumber(text.value)
                        .font(.system(size: 44, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.ink)
                    Text(text.bottom).font(.subheadline).foregroundStyle(Theme.inkSoft)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                // Крупнее внутрь кольца не влезает. Те же цифры есть под кольцами.
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            }
            .frame(maxWidth: 260)
            .contentShape(.circle)
            .matchedTransitionSource(id: ringsID, in: space)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(summary.kcalSpoken). \(summary.proteinSpoken)")
        .accessibilityValue("\(text.top) \(text.value) \(text.bottom)")
        .accessibilityHint("Меняет цифру в центре")
        .accessibilityIdentifier("rings")
    }

    @ViewBuilder private var legend: some View {
        LegendItem(
            title: "Ккал",
            value: "\(summary.total.kcal.wholeText) из \(summary.goal.kcal.wholeText)",
            color: Theme.kcal[0])
        LegendItem(
            title: "Белок",
            value: "\(summary.total.proteinG.wholeText) из \(summary.goal.proteinG.wholeText) г",
            color: Theme.protein[0])
    }

    private var empty: some View {
        VStack(spacing: 8) {
            KineticText(isToday ? "Что было на завтрак?" : "В этот день записей нет")
                .font(.system(.title2, design: .rounded, weight: .bold))
                .foregroundStyle(Theme.ink)
            if isToday {
                Button("Сфотографировать", systemImage: "camera") { open(.photo) }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
            } else {
                // Вчерашнюю тарелку уже не снять.
                Text("Добавь еду кнопкой «+»")
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSoft)
            }
        }
        .multilineTextAlignment(.center)
        .padding(.vertical, 24)
        .card()
    }
}

private struct LegendItem: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 10, height: 10)
            Text(title).foregroundStyle(Theme.inkSoft)
            Text(value)
                .fontWeight(.semibold)
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
                .rollingDigits(value)
        }
        .font(.subheadline)
        .fixedSize()
    }
}

private struct RecentChip: View {
    let food: FoodSuggestion
    /// Растёт вместе со шрифтом, иначе от названия останется одно слово.
    @ScaledMetric(relativeTo: .subheadline) private var maxWidth = 220.0

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(food.name)
                .fontWeight(.semibold)
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
            Text(
                "\(food.grams.shortText) \(food.unit.title) · \(food.total.kcal.wholeText) ккал"
            )
            .monospacedDigit()
            .foregroundStyle(Theme.inkSoft)
        }
        .font(.subheadline)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(maxWidth: maxWidth, alignment: .leading)
        .background(Theme.surface, in: .rect(cornerRadius: 16))
        .accessibilityElement(children: .combine)
        .accessibilityHint("Открывает запись этого блюда")
    }
}

/// Один приём пищи: заголовок с суммой и блюда.
private struct MealCard: View {
    let group: DaySummary.MealGroup
    let open: (AddStart) -> Void
    let delete: (UUID) -> Void

    var body: some View {
        // Ленивый: в дне может быть и 200 записей, а на экране их десять.
        LazyVStack(spacing: 14) {
            HStack {
                Text(group.meal.title)
                Spacer()
                Text("\(group.total.kcal.wholeText) ккал").monospacedDigit()
            }
            .font(.system(.headline, design: .rounded))
            .foregroundStyle(Theme.ink)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            ForEach(group.entries) { entry in
                Divider()
                Button {
                    open(.entry(entry))
                } label: {
                    EntryRow(entry: entry).contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Открывает запись")
                .accessibilityAction(named: "Удалить") { delete(entry.id) }
                .contextMenu {
                    Button("Изменить", systemImage: "pencil") { open(.entry(entry)) }
                    Button("Удалить", systemImage: "trash", role: .destructive) {
                        delete(entry.id)
                    }
                }
            }
        }
        .card()
    }
}

struct EntryRow: View {
    let entry: EntryRecord
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        // Крупный шрифт в две колонки не влезает: цифры встают под название.
        let isLarge = textSize.isAccessibilitySize
        let layout =
            isLarge
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 3))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
        layout {
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.name).foregroundStyle(Theme.ink)
                // Источник виден всегда: оценку модели нельзя принять за точную цифру.
                Text("\(entry.grams.shortText) \(entry.unit.title) · \(entry.source.title)")
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSoft)
            }
            if !isLarge { Spacer(minLength: 0) }
            VStack(alignment: isLarge ? .leading : .trailing, spacing: 3) {
                Text("\(entry.total.kcal.wholeText) ккал")
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.ink)
                Text("белок \(entry.total.proteinG.wholeText) г")
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSoft)
            }
            .monospacedDigit()
            .fixedSize()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
    #Preview("День") {
        if let dependencies = try? Demo.day.dependencies() { TodayView(dependencies) }
    }

    #Preview("Пусто") {
        if let dependencies = try? Demo.empty.dependencies() { TodayView(dependencies) }
    }
#endif
