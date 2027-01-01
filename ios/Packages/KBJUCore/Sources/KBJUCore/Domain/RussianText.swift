import Foundation

/// 1 запись, 2 записи, 5 записей.
public func plural(_ count: Int, _ one: String, _ few: String, _ many: String) -> String {
    let lastTwo = abs(count) % 100
    if (11...14).contains(lastTwo) { return many }
    switch lastTwo % 10 {
    case 1: return one
    case 2...4: return few
    default: return many
    }
}

private let russian = Locale(identifier: "ru_RU")

extension Decimal {
    /// Целое число для больших цифр: `1780`.
    public var wholeText: String { text(maxDigits: 0) }

    /// Число с запятой и без лишних нулей: `60,5`.
    public var shortText: String { text(maxDigits: 2) }

    private func text(maxDigits: Int) -> String {
        formatted(
            .number.precision(.fractionLength(0...maxDigits)).grouping(.never)
                .rounded(rule: .toNearestOrAwayFromZero).locale(russian))
    }

    /// Число, которое ввёл человек: `70,5`, `70.5`, `1 200`. `nil`: это не число.
    /// `Decimal(string:)` не годится: он прочитает `12г` как 12.
    public init?(userText: String) {
        let text = userText.filter { !$0.isWhitespace }.replacingOccurrences(of: ",", with: ".")
        let isPlain = text.utf8.allSatisfy { (48...57).contains($0) || $0 == 46 }
        guard isPlain, text.contains(where: \.isNumber), text.filter({ $0 == "." }).count <= 1,
            let value = Decimal(string: text, locale: Locale(identifier: "en_US_POSIX"))
        else { return nil }
        self = value
    }
}

extension DayKey {
    /// «четверг, 31 декабря»
    public var longTitle: String { text("EEEE, d MMMM") }

    /// «31 декабря 2026»
    public var titleWithYear: String { text("d MMMM y") }

    /// «31 декабря»
    public var title: String { text("d MMMM") }

    /// «четверг»
    public var weekdayTitle: String { text("EEEE") }

    /// «31 дек.», для подписей графика.
    public var shortTitle: String { text("d MMM") }

    fileprivate func text(_ format: String) -> String {
        let calendar = Calendar.gregorian(.gmt)
        guard
            let date = calendar.date(
                from: DateComponents(year: year, month: month.number, day: day))
        else { return description }
        let formatter = DateFormatter()
        formatter.locale = russian
        formatter.calendar = calendar
        formatter.timeZone = .gmt
        formatter.dateFormat = format
        return formatter.string(from: date)
    }

    /// Сколько дней прошло от этого дня до другого.
    func days(until other: DayKey) -> Int {
        let calendar = Calendar.gregorian(.gmt)
        func date(_ key: DayKey) -> Date? {
            calendar.date(
                from: DateComponents(year: key.year, month: key.month.number, day: key.day))
        }
        guard let start = date(self), let end = date(other) else { return 0 }
        return calendar.dateComponents([.day], from: start, to: end).day ?? 0
    }
}

extension MonthKey {
    /// «Декабрь 2026»
    public var title: String {
        let text = DayKey(month: self, day: 1).text("LLLL y")
        return text.prefix(1).uppercased() + text.dropFirst()
    }
}
