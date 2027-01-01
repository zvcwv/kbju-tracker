import KBJUCore
import SwiftUI

/// Сетка месяца: 7 колонок, неделя с понедельника.
struct CalendarGrid: View {
    let summary: MonthSummary
    let today: DayKey
    let canOpen: (MonthSummary.Day) -> Bool
    /// День вырастает из своих колец и возвращается в них.
    let space: Namespace.ID

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)
    private let weekdays = ["пн", "вт", "ср", "чт", "пт", "сб", "вс"]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(weekdays, id: \.self) { name in
                Text(name).font(.caption).foregroundStyle(Theme.inkSoft)
            }
            .accessibilityHidden(true)
            ForEach(0..<summary.month.leadingBlanks, id: \.self) { _ in
                Color.clear.accessibilityHidden(true)
            }
            ForEach(summary.days) { day in
                NavigationLink(value: day.day) {
                    DayCell(
                        day: day, isToday: day.day == today, isFuture: !canOpen(day), space: space)
                }
                .buttonStyle(.plain)
                .disabled(!canOpen(day))
                .accessibilityLabel(day.spoken)
            }
        }
        // Семь колонок самым крупным шрифтом на экран не влезают.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

private struct DayCell: View {
    let day: MonthSummary.Day
    let isToday: Bool
    let isFuture: Bool
    let space: Namespace.ID

    var body: some View {
        VStack(spacing: 4) {
            Text("\(day.day.day)")
                .font(.system(.footnote, design: .rounded, weight: isToday ? .bold : .medium))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(isToday ? Theme.surface : isFuture ? Theme.inkSoft : Theme.ink)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(isToday ? Theme.protein[0] : .clear, in: .capsule)
            MiniRings(
                kcal: day.kcalProgress, protein: day.proteinProgress,
                isComplete: day.isGoalReached
            )
            .frame(maxWidth: 36)
            .matchedTransitionSource(id: day.day, in: space)
            // В будущем колец ещё нет, но место под них остаётся.
            .opacity(isFuture ? 0 : 1)
        }
        .frame(maxWidth: .infinity)
        .contentShape(.rect)
    }
}
