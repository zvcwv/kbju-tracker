import Foundation
import KBJUCore
import Testing

@testable import KBJU

@MainActor
struct TodayStoreTests {
    private let clock = TestClock()

    private func todayStore(_ diary: LocalDiaryStore) -> TodayStore {
        TodayStore(
            diary: diary, history: diary,
            today: { [clock] in DayKey(date: clock.now, timeZone: clock.timeZone) })
    }

    @Test func showsTodayFromDatabase() throws {
        let diary = try makeStore(clock)
        try diary.save(riceDraft())
        let store = todayStore(diary)
        #expect(store.state == .loading)

        store.load()

        #expect(store.state == .loaded(try diary.day(dayKey("2026-12-31"))))
    }

    /// Приложение провисело открытым до утра.
    @Test func newDayStartsEmpty() throws {
        let diary = try makeStore(clock)
        try diary.save(riceDraft())
        let store = todayStore(diary)
        store.load()

        clock.now = moment("2027-01-01T08:00:00+09:00")
        store.load()

        guard case .loaded(let summary) = store.state else {
            Issue.record("День не загрузился")
            return
        }
        #expect(summary.day == dayKey("2027-01-01"))
        #expect(summary.entries.isEmpty)
    }

    @Test func tapChangesCenter() throws {
        let store = todayStore(try makeStore(clock))

        store.tapRing()

        #expect(store.center == .eaten)
    }

    @Test func recentFoodsAreOffered() throws {
        let diary = try makeStore(clock)
        try diary.confirm([ConfirmedFood(suggestion: nil, draft: riceDraft())])
        let store = todayStore(diary)

        store.load()

        #expect(store.recent.map(\.name) == ["Рис"])
    }

    @Test func deletionCanBeUndone() throws {
        let diary = try makeStore(clock)
        let draft = riceDraft()
        try diary.save(draft)
        let store = todayStore(diary)
        store.load()

        store.delete(draft.id)
        #expect(try diary.day(dayKey("2026-12-31")).entries.isEmpty)
        #expect(store.deleted?.name == "Рис")

        store.undoDelete()
        #expect(store.deleted == nil)
        #expect(store.state == .loaded(try diary.day(dayKey("2026-12-31"))))
        #expect(try diary.day(dayKey("2026-12-31")).entries.count == 1)
    }
}
