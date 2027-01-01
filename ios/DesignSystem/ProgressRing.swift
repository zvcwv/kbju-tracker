import SwiftUI

/// Одно кольцо. После 100 % второй виток ложится поверх первого.
struct ProgressRing: View {
    let progress: Double
    let colors: [Color]
    let lineWidth: CGFloat

    @State private var shown = 0.0
    @State private var pulse = 1.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        RingArc(progress: shown, colors: colors, lineWidth: lineWidth)
            .scaleEffect(pulse)
            .onAppear { update(progress) }
            .onChange(of: progress) { old, value in
                update(value)
                if old < 1, value >= 1, !reduceMotion { beat() }
            }
    }

    private func update(_ value: Double) {
        withAnimation(reduceMotion ? nil : Motion.ring) { shown = value }
    }

    /// Не `phaseAnimator`: он навязал бы свою анимацию и дуге, и она отставала бы от головы.
    private func beat() {
        // Сначала кольцо дорастает, потом пульс.
        withAnimation(Motion.snappy.delay(0.45)) {
            pulse = 1.04
        } completion: {
            withAnimation(Motion.snappy) { pulse = 1 }
        }
    }
}

/// Кадр кольца. `Animatable`, чтобы на каждом кадре пересчитывались и дуга, и голова.
private struct RingArc: View, Animatable {
    var progress: Double
    let colors: [Color]
    let lineWidth: CGFloat

    nonisolated var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    private var layout: RingLayout { RingLayout(progress: progress) }

    var body: some View {
        ZStack {
            Circle().stroke(colors[0].opacity(0.14), lineWidth: lineWidth)
            // Пустое кольцо показало бы точку: у линии круглые концы.
            if progress > 0 {
                cap(colors[0], at: 0)
                // Концы у дуги прямые, круглые рисуем сами: иначе градиент заходит за начало
                // и на полном кольце виден резкий стык.
                Circle()
                    .trim(from: 0, to: layout.arc)
                    .stroke(
                        AngularGradient(colors: colors, center: .center), lineWidth: lineWidth
                    )
                    .rotationEffect(.degrees(360 * layout.turn - 90))
                cap(headColor, at: layout.head, shadow: layout.shadow)
            }
        }
        .padding(lineWidth / 2)
    }

    private var headColor: Color { colors[0].mix(with: colors[1], by: layout.arc, in: .device) }

    private func cap(_ color: Color, at turn: Double, shadow: Double = 0) -> some View {
        Circle()
            .fill(color)
            .frame(width: lineWidth, height: lineWidth)
            .shadow(color: .black.opacity(0.28 * shadow), radius: 3, x: 3)
            .frame(maxHeight: .infinity, alignment: .top)
            .offset(y: -lineWidth / 2)
            .rotationEffect(.degrees(360 * turn))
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
        // Один отклик, даже если оба кольца закрылись сразу. Открыл запись и убрал еду: тишина.
        .sensoryFeedback(trigger: closedCount) { old, new in new > old ? .success : nil }
    }

    private var closedCount: Int { [kcal, protein].count { $0 >= 1 } }
}

#Preview("Кольца") {
    @Previewable @State var share = 0.65
    VStack(spacing: 40) {
        DayRings(kcal: share, protein: share * 0.8) {
            Text("\(Int(share * 100)) %").font(
                .system(.largeTitle, design: .rounded, weight: .bold))
        }
        .frame(width: 260)
        Slider(value: $share, in: 0...2.4)
    }
    .padding()
}
