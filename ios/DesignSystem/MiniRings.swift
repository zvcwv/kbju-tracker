import SwiftUI

/// Два кольца размером с клетку календаря. Без анимации: на экране их до 31.
struct MiniRings: View {
    let kcal: Double
    let protein: Double
    /// Закрыты оба. Галочка нужна тем, кто плохо различает цвета.
    let isComplete: Bool

    private let lineWidth: CGFloat = 4
    private let gap: CGFloat = 1.5

    var body: some View {
        ZStack {
            ring(kcal, color: Theme.kcal[0])
            ring(protein, color: Theme.protein[0])
                .padding(lineWidth + gap)
            if isComplete {
                Image(systemName: "checkmark")
                    .font(.system(size: 9, weight: .heavy))
                    .foregroundStyle(Theme.ink)
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private func ring(_ progress: Double, color: Color) -> some View {
        ZStack {
            Circle().stroke(color.opacity(0.16), lineWidth: lineWidth)
            if progress > 0 {
                Circle()
                    .trim(from: 0, to: min(progress, 1))
                    .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
        }
        .padding(lineWidth / 2)
    }
}

#Preview {
    HStack {
        MiniRings(kcal: 0, protein: 0, isComplete: false)
        MiniRings(kcal: 0.7, protein: 0.4, isComplete: false)
        MiniRings(kcal: 1.1, protein: 1, isComplete: true)
    }
    .frame(height: 36)
}
