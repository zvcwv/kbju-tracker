import Foundation
import Testing

@testable import KBJUCore

let seoul = zone("Asia/Seoul")

func draft(
    id: UUID = UUID(), name: String = "Рис", grams: Decimal = 200,
    eatenAt: String = "2026-12-31T12:30:00+09:00"
) -> EntryDraft {
    EntryDraft(
        id: id, name: name, grams: grams,
        per100: Per100(kcal: 130, proteinG: dec("2.7"), carbsG: dec("28.2"), fatG: dec("0.3")),
        source: .label, origin: .manual, meal: .lunch, eatenAt: date(eatenAt))
}

struct EntryRecordTests {
    private let now = date("2026-12-31T13:00:00+09:00")
    private let later = date("2027-01-05T10:00:00+09:00")

    @Test func newEntryGetsTotalsDayAndTimestamps() throws {
        let entry = try EntryRecord(draft: draft(), previous: nil, now: now, timeZone: seoul)

        #expect(entry.total.kcal == 260)
        #expect(entry.total.proteinG == dec("5.4"))
        #expect(entry.dayKey == day("2026-12-31"))
        #expect(entry.createdAt == now)
        #expect(entry.updatedAt == now)
        #expect(entry.deletedAt == nil)
    }

    @Test func inputIsTrimmedAndRounded() throws {
        var input = draft(name: "  Рис \n", grams: dec("33.3333"))
        input.nameKo = "   "
        input.per100.kcal = dec("129.996")

        let entry = try EntryRecord(draft: input, previous: nil, now: now, timeZone: seoul)

        #expect(entry.name == "Рис")
        #expect(entry.nameKo == nil)
        #expect(entry.grams == dec("33.33"))
        #expect(entry.per100.kcal == 130)
    }

    @Test func editKeepsCreationTime() throws {
        let first = try EntryRecord(draft: draft(), previous: nil, now: now, timeZone: seoul)
        var edit = EntryDraft(first)
        edit.grams = 100

        let second = try EntryRecord(draft: edit, previous: first, now: later, timeZone: seoul)

        #expect(second.id == first.id)
        #expect(second.total.kcal == 130)
        #expect(second.createdAt == now)
        #expect(second.updatedAt == later)
    }

    /// Съел в Сеуле в 00:01, поправил граммы в Москве, где ещё вчера. День не сдвигается.
    @Test func editingGramsInOtherTimeZoneKeepsDay() throws {
        let input = draft(eatenAt: "2027-01-01T00:01:00+09:00")
        let first = try EntryRecord(draft: input, previous: nil, now: now, timeZone: seoul)
        var edit = EntryDraft(first)
        edit.grams = 100

        let second = try EntryRecord(
            draft: edit, previous: first, now: later, timeZone: zone("Europe/Moscow"))

        #expect(second.dayKey == day("2027-01-01"))
    }

    @Test func changingTimeMovesDay() throws {
        let first = try EntryRecord(draft: draft(), previous: nil, now: now, timeZone: seoul)
        var edit = EntryDraft(first)
        edit.eatenAt = date("2026-12-30T23:59:00+09:00")

        let second = try EntryRecord(draft: edit, previous: first, now: later, timeZone: seoul)

        #expect(second.dayKey == day("2026-12-30"))
    }

    @Test func wrongInputIsRejected() {
        #expect(throws: DiaryError.emptyName) { try make(draft(name: "  ")) }
        #expect(throws: DiaryError.wrongGrams) { try make(draft(grams: 0)) }
        #expect(throws: DiaryError.wrongGrams) { try make(draft(grams: -5)) }
        #expect(throws: DiaryError.wrongGrams) { try make(draft(grams: .nan)) }
        // Округляется до нуля, а записи с 0 г быть не должно.
        #expect(throws: DiaryError.wrongGrams) { try make(draft(grams: dec("0.004"))) }

        var negative = draft()
        negative.per100.fatG = -1
        #expect(throws: DiaryError.wrongNutrition) { try make(negative) }
    }

    @Test func deletedEntryCannotBeEdited() throws {
        var deleted = try make(draft())
        deleted.deletedAt = now

        #expect(throws: DiaryError.notFound) {
            try EntryRecord(
                draft: EntryDraft(deleted), previous: deleted, now: later, timeZone: seoul)
        }
    }

    @Test func everyErrorHasText() {
        for error in [
            DiaryError.emptyName, .wrongGrams, .wrongNutrition, .wrongGoal, .wrongWeight, .notFound,
        ] {
            #expect(error.errorDescription?.isEmpty == false)
        }
    }

    @Test func unknownSourceSurvivesCoding() throws {
        let data = Data(#"["mfds","label"]"#.utf8)
        let sources = try JSONDecoder().decode([FoodSource].self, from: data)

        #expect(sources == [FoodSource(rawValue: "mfds"), .label])
        #expect(try JSONEncoder().encode(sources) == data)
    }

    @Test func timestampsAreWholeMilliseconds() throws {
        let moment = Date(timeIntervalSinceReferenceDate: 820_000_000.123_456)
        let entry = try EntryRecord(draft: draft(), previous: nil, now: moment, timeZone: seoul)

        #expect(entry.updatedAt == Date(timeIntervalSinceReferenceDate: 820_000_000.123))
    }

    private func make(_ draft: EntryDraft) throws -> EntryRecord {
        try EntryRecord(draft: draft, previous: nil, now: now, timeZone: seoul)
    }
}
