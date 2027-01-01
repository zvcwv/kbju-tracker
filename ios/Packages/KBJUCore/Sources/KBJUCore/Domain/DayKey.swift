import Foundation

/// Календарный день без времени и пояса: `2026-12-31`.
///
/// День записи сохраняется, а не вычисляется из времени каждый раз: пользователь сменил часовой
/// пояс, а прошлые дни остались на месте.
public struct DayKey: Hashable, Sendable {
    public let year: Int
    public let month: MonthKey
    public let day: Int

    public init(date: Date, timeZone: TimeZone) {
        let parts = Calendar.gregorian(timeZone)
            .dateComponents([.year, .month, .day], from: date)
        // Для григорианского календаря эти поля есть всегда.
        month = MonthKey(year: parts.year ?? 1, number: parts.month ?? 1)
        year = month.year
        day = parts.day ?? 1
    }

    public init?(_ text: String) {
        guard let numbers = parseNumbers(text, widths: [4, 2, 2]),
            let month = MonthKey(checkedYear: numbers[0], number: numbers[1]),
            (1...month.dayCount).contains(numbers[2])
        else { return nil }
        self.init(month: month, day: numbers[2])
    }

    init(month: MonthKey, day: Int) {
        self.month = month
        self.year = month.year
        self.day = day
    }

    public func adding(days: Int) -> DayKey {
        let calendar = Calendar.gregorian(.gmt)
        let start = calendar.date(from: DateComponents(year: year, month: month.number, day: day))
        guard let start, let moved = calendar.date(byAdding: .day, value: days, to: start) else {
            return self
        }
        return DayKey(date: moved, timeZone: .gmt)
    }

    /// То же время суток, но в этот день: еду за вчера записывают сегодня.
    public func moment(at time: Date, timeZone: TimeZone) -> Date {
        let calendar = Calendar.gregorian(timeZone)
        var parts = calendar.dateComponents([.hour, .minute, .second], from: time)
        parts.year = year
        parts.month = month.number
        parts.day = day
        return calendar.date(from: parts) ?? time
    }
}

/// Календарный месяц: `2026-12`.
public struct MonthKey: Hashable, Sendable {
    public let year: Int
    public let number: Int

    public init?(_ text: String) {
        guard let numbers = parseNumbers(text, widths: [4, 2]) else { return nil }
        self.init(checkedYear: numbers[0], number: numbers[1])
    }

    init?(checkedYear year: Int, number: Int) {
        guard year >= 1, (1...12).contains(number) else { return nil }
        self.init(year: year, number: number)
    }

    init(year: Int, number: Int) {
        self.year = year
        self.number = number
    }

    public var days: [DayKey] {
        (1...dayCount).map { DayKey(month: self, day: $0) }
    }

    /// Пустые клетки календаря перед первым числом. Неделя начинается с понедельника, какой бы
    /// регион ни стоял в телефоне.
    public var leadingBlanks: Int {
        let calendar = Calendar.gregorian(.gmt)
        let first = calendar.date(from: DateComponents(year: year, month: number, day: 1))
        // У Apple воскресенье это 1, понедельник 2.
        return first.map { (calendar.component(.weekday, from: $0) + 5) % 7 } ?? 0
    }

    public var next: MonthKey {
        number == 12
            ? MonthKey(year: year + 1, number: 1) : MonthKey(year: year, number: number + 1)
    }

    public var previous: MonthKey {
        number == 1
            ? MonthKey(year: year - 1, number: 12) : MonthKey(year: year, number: number - 1)
    }

    var dayCount: Int {
        switch number {
        case 2: isLeapYear ? 29 : 28
        case 4, 6, 9, 11: 30
        default: 31
        }
    }

    private var isLeapYear: Bool {
        year.isMultiple(of: 400) || (year.isMultiple(of: 4) && !year.isMultiple(of: 100))
    }
}

extension DayKey: Comparable, CustomStringConvertible, Codable {
    public var description: String { "\(month)-\(padded(day, 2))" }

    public static func < (left: DayKey, right: DayKey) -> Bool {
        (left.month, left.day) < (right.month, right.day)
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let text = try container.decode(String.self)
        guard let key = DayKey(text) else {
            throw DecodingError.dataCorruptedError(
                in: container, debugDescription: "Нет такого дня: \(text)")
        }
        self = key
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(description)
    }
}

extension MonthKey: Comparable, CustomStringConvertible {
    public var description: String { "\(padded(year, 4))-\(padded(number, 2))" }

    public static func < (left: MonthKey, right: MonthKey) -> Bool {
        (left.year, left.number) < (right.year, right.number)
    }
}

extension Calendar {
    /// Не `Calendar.current`: на телефоне может стоять буддийский или японский календарь.
    static func gregorian(_ timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }
}

private func padded(_ number: Int, _ width: Int) -> String {
    let text = String(number)
    return String(repeating: "0", count: max(0, width - text.count)) + text
}

/// Числа строго заданной длины через дефис. `Int("+1")` это 1, поэтому сначала смотрим на цифры.
private func parseNumbers(_ text: String, widths: [Int]) -> [Int]? {
    let parts = text.split(separator: "-", omittingEmptySubsequences: false)
    guard parts.count == widths.count else { return nil }
    var numbers: [Int] = []
    for (part, width) in zip(parts, widths) {
        guard part.utf8.count == width, part.utf8.allSatisfy({ (48...57).contains($0) }),
            let number = Int(part)
        else { return nil }
        numbers.append(number)
    }
    return numbers
}
