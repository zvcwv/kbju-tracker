import SwiftUI

extension View {
    /// Блик бежит по снимку, пока модель его разбирает. С Reduce Motion снимок бледнеет.
    func scanShine(_ isActive: Bool) -> some View {
        modifier(ScanShine(isActive: isActive))
    }
}

private struct ScanShine: ViewModifier {
    let isActive: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let period = 1.5

    func body(content: Content) -> some View {
        content
            .opacity(isActive && reduceMotion ? 0.6 : 1)
            .overlay {
                if isActive, !reduceMotion {
                    shine.transition(.opacity)
                }
            }
            .animation(Motion.smooth, value: isActive)
    }

    private var shine: some View {
        TimelineView(.animation) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            let share = time.truncatingRemainder(dividingBy: period) / period
            GeometryReader { area in
                LinearGradient(
                    colors: [.clear, .white.opacity(0.6), .clear], startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(width: area.size.width * 0.6)
                // От левого края, где блика ещё не видно, до правого, где уже не видно.
                .offset(x: area.size.width * (share * 1.6 - 0.6))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
