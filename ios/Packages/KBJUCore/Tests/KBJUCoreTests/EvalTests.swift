import Foundation
import KBJUCore
import Synchronization
import Testing

@testable import kbju_eval

struct EvalTests {
    private let photo = EvalCase(
        id: "photo", kind: .photo, file: "rice.jpg", text: nil,
        expected: EvalExpected(names: ["рис", "밥"], grams: 250))
    private let label = EvalCase(
        id: "label", kind: .label, file: "label.jpg", text: nil,
        expected: EvalExpected(
            basis: "per_100", kcal: 421, proteinG: 8, carbsG: 62, fatG: 15))
    private let text = EvalCase(
        id: "text", kind: .text, file: nil, text: "рис 200 г",
        expected: EvalExpected(names: ["рис"], grams: 200))

    private func run(_ cases: [EvalCase], _ vision: FakeVision) async -> EvalReport {
        await EvalRunner(
            vision: vision, image: { _ in jpeg() }, pause: {}, print: { _ in }
        ).run(cases)
    }

    @Test func scoresEveryKind() async {
        let report = await run([photo, label, text], FakeVision())

        // Рис 200 г вместо 250: ошибка 20 %. У текста ошибки нет, среднее 10 %.
        #expect(report.gramsErrors == [Decimal(string: "0.2"), 0])
        #expect(report.dishes == EvalReport.Share(correct: 2, total: 2))
        // Неверен только жир: 14 вместо 15.
        #expect(report.labelFields == EvalReport.Share(correct: 4, total: 5))
        #expect(!report.stoppedByLimit)
        #expect(report.summary.contains("80 %"))
    }

    @Test func wrongDishIsCounted() async {
        var other = photo
        other.expected.names = ["гречка"]

        #expect(await run([other], FakeVision()).dishes == EvalReport.Share(correct: 0, total: 1))
    }

    @Test func dailyLimitStopsTheRun() async {
        let vision = FakeVision(error: .dailyLimit(resetsAt: Date(timeIntervalSince1970: 0)))

        let report = await run([photo, label, text], vision)

        #expect(report.stoppedByLimit)
        #expect(report.done == 0)
        #expect(report.summary.contains("Лимит"))
    }

    @Test func otherErrorsAreSkipped() async {
        let report = await run([photo, label], FakeVision(error: .badResponse))

        #expect(report.failed == 2)
        #expect(!report.stoppedByLimit)
    }

    @Test func missingPhotoIsSkipped() async {
        let report = await EvalRunner(
            vision: FakeVision(), image: { _ in nil }, pause: {}, print: { _ in }
        ).run([photo])

        #expect(report.failed == 1)
    }

    /// Пример в репозитории должен читаться.
    @Test func exampleFileIsValid() throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent()
            .appending(path: "../../../../../eval/cases.json").standardizedFileURL

        let cases = try EvalCase.load(from: root)

        #expect(Set(cases.map(\.kind)) == [.photo, .label, .text])
        #expect(Set(cases.map(\.id)).count == cases.count)
    }

    private func jpeg() -> Data {
        // Прозрачный PNG 1×1.
        Data(
            base64Encoded:
                "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA"
                + "WjR9awAAAABJRU5ErkJggg==") ?? Data()
    }
}
