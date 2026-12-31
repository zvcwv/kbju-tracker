import Foundation

/// Дневной лимит Gemini обнуляется в полночь по Калифорнии.
/// Сдвиг в часах не годится: зимой в Сеуле это 17:00, летом 16:00.
public enum GeminiQuota {
    private static let calendar = Calendar.gregorian(
        TimeZone(identifier: "America/Los_Angeles") ?? .gmt)

    /// Начало текущих суток лимита.
    public static func dayStart(for now: Date) -> Date {
        calendar.startOfDay(for: now)
    }

    public static func nextReset(after now: Date) -> Date {
        let start = dayStart(for: now)
        return calendar.date(byAdding: .day, value: 1, to: start) ?? start
    }
}
