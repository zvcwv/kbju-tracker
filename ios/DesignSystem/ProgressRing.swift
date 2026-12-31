import SwiftUI

/// Одно кольцо. Второй виток после 100 % появится в фазе 6.
struct ProgressRing: View {
    let progress: Double
    let colors: [Color]
    let lineWidth: CGFloat

    @State private var shown = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Circle().stroke(colors[0].opacity(0.14), lineWidth: lineWidth)
            // Пустое кольцо без этой проверки показало бы точку: у линии круглые концы.
            if shown > 0 {
                Circle()
                    .trim(from: 0, to: min(shown, 1))
                    .stroke(
                        // Начало сдвинуто назад, чтобы круглый конец не попал в цвет хвоста.
                        AngularGradient(
                            colors: colors, center: .center, startAngle: .degrees(-20),
                            endAngle: .degrees(340)),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
            }
        }
        .padding(lineWidth / 2)
        .onAppear { update(progress) }
        .onChange(of: progress) { _, value in update(value) }
    }

    private func update(_ value: Double) {
        withAnimation(reduceMotion ? nil : Motion.ring) { shown = value }
    }
}

/// Внешнее кольцо ккал, внутреннее белок, в центре текст.
struct DayRings<Center: View>: View {
    let kcal: Double
    let protein: Double
    @ViewBuilder let center: Center

    private let lineWidth: CGFloat = 22
    private let gap: CGFloat = 6

    var body: some View {
        ZStack {
            ProgressRing(progress: kcal, colors: Theme.kcal, lineWidth: lineWidth)
            ProgressRing(progress: protein, colors: Theme.protein, lineWidth: lineWidth)
                .padding(lineWidth + gap)
            center
                .padding(2 * (lineWidth + gap) + 8)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

#Preview("Кольца") {
    @Previewable @State var share = 0.65
    VStack(spacing: 40) {
        DayRings(kcal: share, protein: share * 0.8) {
            Text("\(Int(share * 100)) %").font(
                .system(.largeTitle, design: .rounded, weight: .bold))
        }
        .frame(width: 260)
        Slider(value: $share, in: 0...1.4)
    }
    .padding()
}
