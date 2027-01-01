import SwiftUI

extension View {
    /// Строки появляются по очереди. Касаться их можно сразу, анимация ввод не держит.
    func appearing(_ index: Int) -> some View {
        modifier(Appearing(index: index))
    }
}

private struct Appearing: ViewModifier {
    let index: Int
    @State private var isShown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(isShown ? 1 : 0)
            .offset(y: isShown || reduceMotion ? 0 : 24)
            .onAppear {
                // Двадцатое блюдо не должно ждать две секунды.
                let delay = reduceMotion ? 0 : Double(min(index, 5)) * 0.07
                withAnimation(Motion.smooth.delay(delay)) { isShown = true }
            }
    }
}
