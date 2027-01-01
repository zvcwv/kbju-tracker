import Foundation
import KBJUCore
import Testing

@testable import KBJU

@MainActor
struct MonthStoreTests {
    private func summary(_ store: MonthStore) throws -> MonthSummary {
        guard case .loaded(let summary) = store.state else {
            throw CocoaError(.featureUnsupported)
        }
        return summary
    }

    @Test func opensOnTheCurrentMonthAndStopsThere() throws {
        let store = MonthStore(try Demo.empty.dependencies())
        #expect(store.state == .loading)

        store.load()

        #expect(try summary(store).month.title == "Декабрь 2026")
        #expect(!store.canShowNext)
        store.showNext()
        #expect(store.month.title == "Декабрь 2026")
        store.showPrevious()
        #expect(try summary(store).month.title == "Ноябрь 2026")
        #expect(store.canShowNext)
    }

    @Test func futureDaysOpenOnlyWithEntries() throws {
        let dependencies = try Demo.empty.dependencies()
        // Записано в часовом поясе, где завтра уже наступило.
        try dependencies.diary.save(riceDraft(eatenAt: "2027-01-01T08:00:00+09:00"))
        let store = MonthStore(dependencies)
        let december = try dependencies.diary.month(dependencies.today.month)
        let january = try dependencies.diary.month(dependencies.today.month.next)

        #expect(december.days.allSatisfy(store.canOpen))
        #expect(january.days.filter(store.canOpen).map(\.day.day) == [1])
    }

    /// Готовность фазы 5: 60 дней, записи у самой полуночи, пропуски и смена цели.
    /// Ожидаемые числа посчитаны отдельно от приложения.
    @Test func sixtyDaysAddUp() throws {
        let clock = TestClock("2026-12-10T09:00:00+09:00")
        let diary = try makeStore(clock)
        // С 10 декабря цель 2000, до этого стандартные 2600.
        try diary.setGoal(Nutrition(kcal: 2000, proteinG: 100, carbsG: 250, fatG: 60))
        clock.now = moment("2026-12-31T19:30:00+09:00")

        let first = dayKey("2026-11-02")
        for index in 0..<60 where index % 10 != 9 {
            let day = first.adding(days: index)
            // Чётные дни 2000 ккал и 100 г белка, нечётные 2600 и 130.
            let half: Decimal = index.isMultiple(of: 2) ? 1000 : 1300
            for time in ["00:00:00", "23:59:59"] {
                try diary.save(
                    EntryDraft(
                        id: UUID(), name: "Еда", nameKo: nil, grams: half,
                        per100: Per100(kcal: 100, proteinG: 5, carbsG: 10, fatG: 2),
                        source: .manual, origin: .manual, meal: .snack,
                        eatenAt: moment("\(day)T\(time)+09:00")))
            }
        }

        let november = try diary.month(first.month)
        // 29 дней с 2 ноября, без индексов 9 и 19. Цель 2600 закрывают только нечётные.
        #expect(november.daysLogged == 27)
        #expect(november.daysOnGoal == 12)
        // 15 дней по 2000 и 12 по 2600: 61200 / 27.
        #expect(november.averageKcal == Decimal(string: "2266.67"))
        #expect(november.averageProteinG == Decimal(string: "113.33"))

        let december = try diary.month(first.month.next)
        // Индексы 29–59 без 29, 39, 49, 59: 31 декабря пустой.
        #expect(december.daysLogged == 27)
        // До 10 декабря (индекс 38) нечётные 31, 33, 35, 37. Потом все 38–58 без 39 и 49.
        #expect(december.daysOnGoal == 4 + 19)
        // 15 по 2000 и 12 по 2600.
        #expect(december.averageKcal == Decimal(string: "2266.67"))
        #expect(december.days.last?.entryCount == 0)
    }
}
