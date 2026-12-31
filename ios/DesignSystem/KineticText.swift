import SwiftUI

/// Заголовок, слова которого выезжают снизу по очереди. Для заголовков и итогов, не для списков.
///
/// Рисует обычный `Text`, поэтому переносы строк, крупный шрифт и VoiceOver работают сами.
struct KineticText: View {
    let text: String

    @State private var elapsed = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        words
            .textRenderer(
                WordRenderer(
                    elapsed: elapsed, timing: KineticTiming(wordCount: wordCount),
                    isMoving: !reduceMotion)
            )
            .onAppear { play() }
            .onChange(of: text) { play() }
            .accessibilityLabel(text)
    }

    private var wordCount: Int { text.split(separator: " ").count }

    /// Метка на каждом слове: по ней рисование отличает одно слово от другого.
    private var words: Text {
        text.split(separator: " ").enumerated().reduce(Text(verbatim: "")) { result, word in
            let space = word.offset == 0 ? "" : " "
            let part = Text(verbatim: space + word.element)
                .customAttribute(WordAttribute(index: word.offset))
            return Text("\(result)\(part)")
        }
    }

    private func play() {
        elapsed = 0
        withAnimation(.linear(duration: KineticTiming.total)) { elapsed = KineticTiming.total }
    }
}

/// Шаг 40 мс между словами, всё вместе не дольше 400 мс.
struct KineticTiming {
    static let total = 0.4
    static let step = 0.04
    private static let shortestWord = 0.16

    let wordCount: Int

    /// Насколько слово уже появилось: от 0 до 1.
    func progress(word: Int, elapsed: Double) -> Double {
        let gaps = Double(max(wordCount - 1, 1))
        // В длинном заголовке шаг короче, иначе последние слова не успеют.
        let step = min(Self.step, (Self.total - Self.shortestWord) / gaps)
        let duration = Self.total - step * Double(max(wordCount - 1, 0))
        let linear = min(max((elapsed - step * Double(word)) / duration, 0), 1)
        // Быстрый старт и мягкая остановка.
        return 1 - pow(1 - linear, 3)
    }
}

private struct WordAttribute: TextAttribute {
    let index: Int
}

private struct WordRenderer: TextRenderer {
    var elapsed: Double
    let timing: KineticTiming
    let isMoving: Bool

    var animatableData: Double {
        get { elapsed }
        set { elapsed = newValue }
    }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        for line in layout {
            for run in line {
                let word = run[WordAttribute.self]?.index ?? 0
                let progress = timing.progress(word: word, elapsed: elapsed)
                var copy = context
                copy.opacity = progress
                if isMoving {
                    copy.translateBy(
                        x: 0, y: line.typographicBounds.rect.height / 2 * (1 - progress))
                }
                copy.draw(run)
            }
        }
    }
}

#Preview {
    @Previewable @State var run = 0
    VStack(spacing: 24) {
        KineticText("Что было на завтрак?")
            .font(.system(.largeTitle, design: .rounded, weight: .bold))
            .id(run)
        Button("Ещё раз") { run += 1 }
    }
    .padding()
}
