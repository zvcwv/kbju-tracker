import SwiftUI

extension View {
    /// Цифры прокручиваются до нового значения. С Reduce Motion меняются сразу.
    func rollingDigits(_ text: String) -> some View {
        modifier(RollingDigits(text: text))
    }
}

private struct RollingDigits: ViewModifier {
    let text: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .contentTransition(reduceMotion ? .opacity : .numericText(value: number))
            .animation(Motion.snappy, value: text)
    }

    /// Число из текста: по нему цифры знают, вверх крутиться или вниз.
    private var number: Double { Double(text.filter(\.isNumber)) ?? 0 }
}

/// Большая цифра, которая при открытии экрана докручивается от нуля.
struct RollingNumber: View {
    let text: String

    @State private var isShown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        let shown = isShown || reduceMotion ? text : "0"
        Text(shown)
            .monospacedDigit()
            .rollingDigits(shown)
            .onAppear { isShown = true }
            .accessibilityLabel(text)
    }
}
