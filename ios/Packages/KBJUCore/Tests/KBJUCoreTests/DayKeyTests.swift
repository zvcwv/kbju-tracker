import Foundation
import Testing

@testable import KBJUCore

func date(_ text: String) -> Date {
    guard let value = try? Date(text, strategy: .iso8601) else { fatalError("Не дата: \(text)") }
    return value
}

func zone(_ identifier: String) -> TimeZone {
    guard let value = TimeZone(identifier: identifier) else { fatalError("Нет пояса") }
    return value
}

func day(_ text: String) -> DayKey {
    guard let value = DayKey(text) else { fatalError("Не день: \(text)") }
    return value
}

func month(_ text: String) -> MonthKey {
    guard let value = MonthKey(text) else { fatalError("Не месяц: \(text)") }
    return value
}

struct DayKeyTests {
    private let seoul = zone("Asia/Seoul")

    @Test func minuteBeforeMidnightInSeoul() {
        let key = DayKey(date: date("2026-12-31T23:59:00+09:00"), timeZone: seoul)

        #expect(key.description == "2026-12-31")
    }

    @Test func minuteAfterMidnightInSeoul() {
        let key = DayKey(date: date("2027-01-01T00:01:00+09:00"), timeZone: seoul)

        #expect(key.description == "2027-01-01")
    }

    @Test func sameMomentIsDifferentDayInOtherTimeZone() {
        let moment = date("2027-01-01T00:01:00+09:00")

        #expect(DayKey(date: moment, timeZone: zone("Europe/Moscow")).description == "2026-12-31")
        #expect(DayKey(date: moment, timeZone: seoul).description == "2027-01-01")
    }

    /// В ночь перевода часов в сутках 23 часа. День всё равно один.
    @Test func daylightSavingNight() {
        let losAngeles = zone("America/Los_Angeles")

        let before = DayKey(date: date("2026-03-08T01:59:00-08:00"), timeZone: losAngeles)
        let after = DayKey(date: date("2026-03-08T23:59:00-07:00"), timeZone: losAngeles)

        #expect(before == day("2026-03-08"))
        #expect(after == day("2026-03-08"))
    }

    @Test(arguments: [
        "", "2026-2-01", "2026-02-30", "2026-13-01", "2026-00-10", "2026-02-01 ", "2026/02/01",
        "+026-02-01", "2026-02-0١", "2027-02-29", "0000-01-01",
    ])
    func rejectsWrongText(text: String) {
        #expect(DayKey(text) == nil)
    }

    @Test func leapDayExists() {
        #expect(DayKey("2028-02-29") != nil)
    }

    @Test func addsDaysAcrossYear() {
        #expect(day("2026-12-31").adding(days: 1) == day("2027-01-01"))
        #expect(day("2027-01-01").adding(days: -1) == day("2026-12-31"))
        #expect(day("2027-01-13").adding(days: -13) == day("2026-12-31"))
    }

    @Test func sameTimeOnAnotherDay() {
        let evening = date("2026-12-31T19:30:00+09:00")

        #expect(
            day("2026-12-30").moment(at: evening, timeZone: seoul)
                == date("2026-12-30T19:30:00+09:00"))
    }

    /// 8 марта в Лос-Анджелесе после 1:59 сразу 3:00. День всё равно тот же.
    @Test func missingHourStaysInTheSameDay() {
        let losAngeles = zone("America/Los_Angeles")
        let night = date("2026-03-09T02:30:00-07:00")

        let moment = day("2026-03-08").moment(at: night, timeZone: losAngeles)

        #expect(DayKey(date: moment, timeZone: losAngeles) == day("2026-03-08"))
    }

    @Test func daysAreOrdered() {
        #expect(day("2026-09-30") < day("2026-10-01"))
        #expect(day("2026-12-31") < day("2027-01-01"))
    }

    @Test func codesAsPlainString() throws {
        let data = try JSONEncoder().encode([day("2026-12-31")])

        #expect(String(data: data, encoding: .utf8) == #"["2026-12-31"]"#)
        #expect(try JSONDecoder().decode([DayKey].self, from: data) == [day("2026-12-31")])
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode([DayKey].self, from: Data(#"["2026-02-30"]"#.utf8))
        }
    }
}

struct MonthKeyTests {
    @Test func monthOfDay() {
        #expect(day("2026-12-31").month == month("2026-12"))
    }

    @Test(arguments: [("2027-02", 28), ("2028-02", 29), ("2026-12", 31), ("2026-11", 30)])
    func daysInMonth(text: String, count: Int) {
        let days = month(text).days

        #expect(days.count == count)
        #expect(days.first?.description == "\(text)-01")
        #expect(days.last?.description == "\(text)-\(count)")
    }

    /// Июнь 2026 начинается в понедельник, ноябрь 2026 в воскресенье, декабрь во вторник.
    @Test(arguments: [("2026-06", 0), ("2026-12", 1), ("2026-11", 6)])
    func blanksBeforeTheFirstDay(text: String, count: Int) {
        #expect(month(text).leadingBlanks == count)
    }

    @Test func neighboursAcrossYear() {
        #expect(month("2026-12").next == month("2027-01"))
        #expect(month("2027-01").previous == month("2026-12"))
        #expect(month("2026-12") < month("2027-01"))
    }

    @Test(arguments: ["2026", "2026-13", "2026-1", "2026-00"])
    func rejectsWrongText(text: String) {
        #expect(MonthKey(text) == nil)
    }
}
