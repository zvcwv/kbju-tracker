import Foundation
import KBJUCore

/// `make eval`: качество распознавания на своих фото. Тратит дневной лимит Gemini,
/// поэтому запускает только владелец.
@main
struct KBJUEval {
    static func main() async {
        // Ключ только из переменной окружения: в файл и в аргументы он не попадает.
        guard let key = ProcessInfo.processInfo.environment["GEMINI_API_KEY"], !key.isEmpty else {
            stop("Нет переменной GEMINI_API_KEY. Как её задать: docs/AI_FOOD.md, «Оценка качества»")
        }
        guard CommandLine.arguments.count == 2 else { stop("Нужен путь к cases.json") }
        let file = URL(filePath: CommandLine.arguments[1])
        guard let cases = try? EvalCase.load(from: file) else {
            stop("Не удалось прочитать \(file.path())")
        }

        let photos = file.deletingLastPathComponent().appending(path: "photos")
        let vision = GeminiVision(
            secrets: InMemorySecretStore([.geminiKey: key]), model: .standard,
            now: { Date() }, journal: { _ in })
        let report = await EvalRunner(
            vision: vision, image: { try? Data(contentsOf: photos.appending(path: $0)) },
            pause: { try? await Task.sleep(for: .seconds(6)) }, print: { print($0) }
        ).run(cases)
        print(report.summary)
    }

    private static func stop(_ message: String) -> Never {
        print(message)
        exit(1)
    }
}
