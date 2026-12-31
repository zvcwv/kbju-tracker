import Foundation

/// Время на часах: `09:05`.
struct ClockTime: CustomStringConvertible {
    let description: String

    init(date: Date, timeZone: TimeZone) {
        let parts = Calendar.gregorian(timeZone).dateComponents([.hour, .minute], from: date)
        description = [parts.hour ?? 0, parts.minute ?? 0]
            .map { $0 < 10 ? "0\($0)" : "\($0)" }
            .joined(separator: ":")
    }

    /// «в 17:00» или «завтра в 17:00».
    static func soon(_ date: Date, now: Date, timeZone: TimeZone) -> String {
        let clock = ClockTime(date: date, timeZone: timeZone)
        let isToday =
            DayKey(date: date, timeZone: timeZone) == DayKey(date: now, timeZone: timeZone)
        return isToday ? "в \(clock)" : "завтра в \(clock)"
    }
}
