import Foundation

/// Всё, что показывает экран одного дня.
public struct DaySummary: Sendable, Equatable {
    public let day: DayKey
    public let entries: [EntryRecord]

    public init(day: DayKey, entries: [EntryRecord]) {
        self.day = day
        self.entries = entries
    }
}
