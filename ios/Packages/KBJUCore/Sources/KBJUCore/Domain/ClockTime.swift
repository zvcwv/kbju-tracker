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
}
