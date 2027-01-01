import SwiftUI

/// Полоска углеводов или жиров с подписью и цифрой.
struct MacroBar: View {
    let title: String
    let value: String
    let progress: Double
    let color: Color

    @State private var shown = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(Theme.inkSoft)
            Text(value)
                .font(.system(.body, design: .rounded, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
                .rollingDigits(value)
            Capsule()
                .fill(color.opacity(0.16))
                .frame(height: 8)
                .overlay(alignment: .leading) {
                    GeometryReader { area in
                        Capsule()
                            .fill(color)
                            .frame(width: area.size.width * min(shown, 1))
                    }
                }
                .clipShape(.capsule)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(value)
        .onAppear { update(progress) }
        .onChange(of: progress) { _, value in update(value) }
    }

    private func update(_ value: Double) {
        withAnimation(reduceMotion ? nil : Motion.ring) { shown = value }
    }
}

#Preview {
    MacroBar(title: "Углеводы", value: "210 из 370 г", progress: 0.57, color: Theme.carbs)
        .padding()
}
