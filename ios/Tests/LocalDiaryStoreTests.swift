import Foundation
import KBJUCore
import SwiftData
import Testing

@testable import KBJU

/// Часы, которые тест переводит сам.
@MainActor
final class TestClock {
    var now: Date
    var timeZone: TimeZone

    init(_ text: String = "2026-12-31T13:00:00+09:00", zone: String = "Asia/Seoul") {
        now = moment(text)
        timeZone = TimeZone(identifier: zone) ?? .gmt
    }
}

func moment(_ text: String) -> Date {
    guard let value = try? Date(text, strategy: .iso8601) else { fatalError("Не дата: \(text)") }
    return value
}

func dayKey(_ text: String) -> DayKey {
    guard let value = DayKey(text) else { fatalError("Не день: \(text)") }
    return value
}

@MainActor
func makeStore(_ clock: TestClock, container: ModelContainer? = nil) throws -> LocalDiaryStore {
    LocalDiaryStore(
        container: try container ?? DiaryDatabase.inMemory(),
        now: { clock.now }, timeZone: { clock.timeZone })
}

func riceDraft(
    id: UUID = UUID(), grams: Decimal = 200, eatenAt: String = "2026-12-31T12:30:00+09:00"
) -> EntryDraft {
    EntryDraft(
        id: id, name: "Рис", nameKo: "밥", grams: grams,
        per100: Per100(kcal: 130, proteinG: 3, carbsG: 28, fatG: 1),
        source: .label, origin: .text, meal: .lunch, eatenAt: moment(eatenAt))
}

@MainActor
struct LocalDiaryStoreTests {
    private let clock = TestClock()
    private let today = dayKey("2026-12-31")

    @Test func savedEntryIsInItsDay() throws {
        let store = try makeStore(clock)
        let draft = riceDraft()

        try store.save(draft)

        let entries = try store.day(today).entries
        #expect(entries.map(\.id) == [draft.id])
        #expect(entries.first?.total.kcal == 260)
        #expect(entries.first?.nameKo == "밥")
        #expect(entries.first.map(EntryDraft.init) == draft)
        #expect(try store.day(dayKey("2026-12-30")).entries.isEmpty)
    }

    @Test func midnightSplitsDays() throws {
        let store = try makeStore(clock)
        try store.save(riceDraft(eatenAt: "2026-12-31T23:59:00+09:00"))
        try store.save(riceDraft(eatenAt: "2027-01-01T00:01:00+09:00"))

        #expect(try store.day(today).entries.count == 1)
        #expect(try store.day(dayKey("2027-01-01")).entries.count == 1)
    }

    @Test func savingSameIDEditsEntry() throws {
        let store = try makeStore(clock)
        var draft = riceDraft()
        try store.save(draft)

        clock.now = moment("2026-12-31T14:00:00+09:00")
        draft.grams = 100
        draft.nameKo = nil
        try store.save(draft)

        let entry = try #require(try store.day(today).entries.first)
        #expect(try store.day(today).entries.count == 1)
        #expect(entry.total.kcal == 130)
        #expect(entry.nameKo == nil)
        #expect(entry.createdAt == moment("2026-12-31T13:00:00+09:00"))
        #expect(entry.updatedAt == clock.now)
    }

    @Test func pastDaysStayWhenTimeZoneChanges() throws {
        let store = try makeStore(clock)
        var draft = riceDraft(eatenAt: "2026-12-31T00:01:00+09:00")
        try store.save(draft)

        clock.timeZone = TimeZone(identifier: "Europe/Moscow") ?? .gmt
        draft.grams = 50
        try store.save(draft)

        #expect(try store.day(today).entries.count == 1)
    }

    @Test func deletedEntryDisappearsAndComesBack() throws {
        let store = try makeStore(clock)
        let draft = riceDraft()
        try store.save(draft)

        clock.now = moment("2026-12-31T14:00:00+09:00")
        try store.delete(draft.id)
        #expect(try store.day(today).entries.isEmpty)
        #expect(throws: DiaryError.notFound) { try store.save(draft) }

        clock.now = moment("2026-12-31T15:00:00+09:00")
        try store.restore(draft.id)
        let entry = try #require(try store.day(today).entries.first)
        #expect(entry.deletedAt == nil)
        // Иначе при импорте старого бэкапа удаление победило бы возврат.
        #expect(entry.updatedAt == clock.now)
    }

    @Test func unknownIDIsAnError() throws {
        let store = try makeStore(clock)

        #expect(throws: DiaryError.notFound) { try store.delete(UUID()) }
        #expect(throws: DiaryError.notFound) { try store.restore(UUID()) }
    }

    @Test func wrongDraftChangesNothing() throws {
        let store = try makeStore(clock)
        let draft = riceDraft()
        try store.save(draft)

        #expect(throws: DiaryError.wrongGrams) {
            try store.save(riceDraft(id: draft.id, grams: 0))
        }
        #expect(try store.day(today).entries.first?.grams == 200)
    }

    @Test func entriesAreSortedByTime() throws {
        let store = try makeStore(clock)
        let dinner = riceDraft(eatenAt: "2026-12-31T19:00:00+09:00")
        let breakfast = riceDraft(eatenAt: "2026-12-31T08:00:00+09:00")
        try store.save(dinner)
        try store.save(breakfast)

        #expect(try store.day(today).entries.map(\.id) == [breakfast.id, dinner.id])
    }

    @Test func changesAreOnDisk() throws {
        let url = try temporaryDatabaseURL()
        let draft = riceDraft()
        try makeStore(clock, container: DiaryDatabase.open(at: url)).save(draft)

        let reopened = try makeStore(clock, container: DiaryDatabase.open(at: url))
        #expect(try reopened.day(today).entries.map(\.id) == [draft.id])
    }

    @Test func dayHasTotalAndDefaultGoal() throws {
        let store = try makeStore(clock)
        try store.save(riceDraft(grams: 200))
        try store.save(riceDraft(grams: 100))

        let summary = try store.day(today)

        #expect(summary.total.kcal == 390)
        #expect(summary.goal == GoalRecord.defaultTarget)
    }

    @Test func newGoalDoesNotChangePastDays() throws {
        let store = try makeStore(clock)
        try store.setGoal(target(2700))

        clock.now = moment("2027-01-05T09:00:00+09:00")
        try store.setGoal(target(2800))
        try store.setGoal(target(2850))

        #expect(try store.day(dayKey("2026-12-30")).goal == GoalRecord.defaultTarget)
        #expect(try store.day(today).goal.kcal == 2700)
        #expect(try store.day(dayKey("2027-01-04")).goal.kcal == 2700)
        #expect(try store.day(dayKey("2027-01-05")).goal.kcal == 2850)
    }

    @Test func wrongGoalIsRejected() throws {
        let store = try makeStore(clock)

        #expect(throws: DiaryError.wrongGoal) { try store.setGoal(target(0)) }
        #expect(try store.day(today).goal == GoalRecord.defaultTarget)
    }

    @Test func monthCollectsOnlyItsOwnLiveEntries() throws {
        let store = try makeStore(clock)
        let deleted = riceDraft(eatenAt: "2026-12-15T12:00:00+09:00")
        try store.save(deleted)
        try store.delete(deleted.id)
        try store.save(riceDraft(eatenAt: "2026-11-30T23:59:00+09:00"))
        try store.save(riceDraft(eatenAt: "2026-12-01T00:01:00+09:00"))
        try store.save(riceDraft(eatenAt: "2026-12-31T23:59:00+09:00"))
        try store.save(riceDraft(eatenAt: "2027-01-01T00:01:00+09:00"))

        let summary = try store.month(today.month)

        #expect(summary.days.count == 31)
        #expect(summary.days.filter { $0.entryCount > 0 }.map(\.day.day) == [1, 31])
        #expect(summary.averageKcal == 260)
    }

    @Test func secondWeightReplacesFirst() throws {
        let store = try makeStore(clock)
        try store.setWeight(70, on: today)
        try store.setWeight(71, on: today)
        try store.setWeight(69, on: dayKey("2026-12-01"))

        let weights = try store.weights(from: dayKey("2026-12-01"), to: today)

        #expect(weights.map(\.kg) == [69, 71])
        #expect(try store.weights(from: dayKey("2026-12-02"), to: today).count == 1)
        #expect(throws: DiaryError.wrongWeight) { try store.setWeight(7, on: today) }
    }

    @Test func adviceUsesWeightsAndGoalDate() throws {
        let store = try makeStore(clock)
        #expect(try store.goalAdvice() == .notEnoughData)

        for offset in 0..<14 {
            try store.setWeight(70, on: today.adding(days: -offset))
        }
        #expect(try store.goalAdvice() == .raiseKcal(by: 150))

        try store.setGoal(target(2750))
        #expect(try store.goalAdvice() == .tooEarly)
    }

    private func target(_ kcal: Decimal) -> Nutrition {
        Nutrition(kcal: kcal, proteinG: 120, carbsG: 370, fatG: 70)
    }
}
