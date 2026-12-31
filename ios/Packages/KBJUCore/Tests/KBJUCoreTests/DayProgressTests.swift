import Foundation
import Testing

@testable import KBJUCore

struct DayProgressTests {
    private func summary(kcal: Decimal, protein: Decimal = 0) -> DaySummary {
        DaySummary(
            day: day("2026-12-31"),
            entries: [entry("2026-12-31", kcal: kcal, protein: protein)],
            goal: Nutrition(kcal: 2600, proteinG: 120, carbsG: 370, fatG: 70))
    }

    @Test func ringsShowShareOfGoal() {
        let summary = summary(kcal: 1300, protein: 150)

        #expect(summary.kcalProgress == 0.5)
        #expect(summary.proteinProgress == 1.25)
        #expect(summary.carbsProgress == 0)
    }

    /// Цель по жирам может быть нулевой: делить на неё нельзя.
    @Test func zeroGoalDoesNotBreakBar() {
        #expect(progress(5, of: 0) == 0)
    }

    @Test(arguments: [
        (RingCenter.remaining, Decimal(1780), "ещё", "820", "ккал"),
        (.eaten, 1780, "съедено", "1780", "из 2600 ккал"),
        (.percent, 1780, "от цели", "68 %", "ккал"),
        // Осталось меньше единицы: «ещё 0» читалось бы как «цель есть».
        (.remaining, Decimal(string: "2599.6")!, "ещё", "1", "ккал"),
        (.percent, Decimal(string: "2599.6")!, "от цели", "99 %", "ккал"),
        (.remaining, 2600, "цель есть", "+0", "ккал"),
        (.remaining, 2740, "цель есть", "+140", "ккал"),
        (.percent, 2740, "от цели", "105 %", "ккал"),
    ])
    func centerText(
        center: RingCenter, kcal: Decimal, top: String, value: String, bottom: String
    ) {
        let text = center.text(for: summary(kcal: kcal))

        #expect(text.top == top)
        #expect(text.value == value)
        #expect(text.bottom == bottom)
    }

    @Test func tapGoesInCircle() {
        #expect(RingCenter.remaining.next == .eaten)
        #expect(RingCenter.eaten.next == .percent)
        #expect(RingCenter.percent.next == .remaining)
    }

    @Test func voiceOverReadsWholeRing() {
        let summary = summary(kcal: 1780, protein: 61)

        #expect(summary.kcalSpoken == "Калории: 1780 из 2600, 68 процентов")
        #expect(summary.proteinSpoken == "Белок: 61 из 120 граммов, 50 процентов")
    }

    @Test func entriesAreGroupedByMeal() {
        var dinner = entry("2026-12-31", kcal: 300)
        dinner.meal = .dinner
        var breakfast = entry("2026-12-31", kcal: 100)
        breakfast.meal = .breakfast
        let summary = DaySummary(
            day: day("2026-12-31"), entries: [dinner, breakfast, breakfast], goal: .zero)

        #expect(summary.meals.map(\.meal) == [.breakfast, .dinner])
        #expect(summary.meals.map(\.total.kcal) == [200, 300])
    }
}

struct RussianTextTests {
    @Test(arguments: [
        (0, "записей"), (1, "запись"), (2, "записи"), (4, "записи"), (5, "записей"),
        (11, "записей"), (12, "записей"), (21, "запись"), (22, "записи"), (111, "записей"),
    ])
    func plurals(count: Int, expected: String) {
        #expect(plural(count, "запись", "записи", "записей") == expected)
    }

    @Test func wholeNumbers() {
        #expect(dec("1779.5").wholeText == "1780")
        #expect(dec("0.4").wholeText == "0")
        #expect(dec("12345").wholeText == "12345")
    }

    @Test func amountsKeepHundredths() {
        #expect(dec("120").shortText == "120")
        #expect(dec("60.5").shortText == "60,5")
    }

    @Test func longDayTitle() {
        #expect(day("2026-12-31").longTitle == "четверг, 31 декабря")
        #expect(day("2027-01-01").longTitle == "пятница, 1 января")
        #expect(day("2026-12-31").titleWithYear == "31 декабря 2026")
    }

    @Test(arguments: [
        ("2600", "2600"), (" 70,5 ", "70.5"), ("70.5", "70.5"), ("1 200", "1200"),
        ("1\u{00A0}200", "1200"), ("0", "0"), (",5", "0.5"), ("5,", "5"),
    ])
    func userNumbers(input: String, expected: String) {
        #expect(Decimal(userText: input) == dec(expected))
    }

    @Test(arguments: ["", " ", "-5", "+5", "1,2,3", "12г", "1e5", ",", "٣"])
    func wrongUserNumbers(input: String) {
        #expect(Decimal(userText: input) == nil)
    }
}

struct BackupReminderTests {
    private let now = date("2026-12-31T19:30:00+09:00")

    private func reminder(_ last: String?, hasEntries: Bool = true) -> BackupReminder {
        BackupReminder(
            lastExport: last.map(date), hasEntries: hasEntries, now: now, timeZone: seoul)
    }

    @Test func sevenDaysAreStillFine() {
        #expect(!reminder("2026-12-24T00:01:00+09:00").isNeeded)
        #expect(reminder("2026-12-23T23:59:00+09:00").isNeeded)
    }

    @Test func neverExportedDiaryNeedsBackup() {
        #expect(reminder(nil).isNeeded)
        #expect(!reminder(nil, hasEntries: false).isNeeded)
    }

    @Test func textSaysHowLongAgo() {
        #expect(reminder("2026-12-31T08:00:00+09:00").text == "Последний экспорт сегодня")
        #expect(reminder("2026-12-30T23:59:00+09:00").text == "Последний экспорт вчера")
        #expect(reminder("2026-12-29T12:00:00+09:00").text == "Последний экспорт 2 дня назад")
        #expect(reminder("2026-12-10T12:00:00+09:00").text == "Последний экспорт 21 день назад")
        #expect(reminder(nil).text == "Экспорта ещё не было")
    }

    /// Часы телефона перевели назад: «−3 дня назад» показывать нельзя.
    @Test func futureExportIsToday() {
        #expect(reminder("2027-01-03T12:00:00+09:00").text == "Последний экспорт сегодня")
    }
}
