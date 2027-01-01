import Testing

@testable import KBJUCore

struct CalendarTextTests {
    @Test func dayTitles() {
        #expect(day("2026-12-31").title == "31 декабря")
        #expect(day("2026-12-31").weekdayTitle == "четверг")
        #expect(day("2026-12-31").shortTitle == "31 дек.")
    }

    /// Месяц сам по себе стоит в именительном падеже: «Декабрь», а не «Декабря».
    @Test(arguments: [("2026-12", "Декабрь 2026"), ("2027-05", "Май 2027")])
    func monthTitle(text: String, title: String) {
        #expect(month(text).title == title)
    }
}
