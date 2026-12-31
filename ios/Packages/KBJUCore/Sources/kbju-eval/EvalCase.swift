import Foundation
import KBJUCore

/// Один пример из `eval/cases.json`: что показать модели и что должно получиться.
struct EvalCase: Decodable {
    var id: String
    var kind: AnalysisKind
    /// Имя файла в `eval/photos/`.
    var file: String?
    var text: String?
    var expected: EvalExpected

    static func load(from url: URL) throws -> [EvalCase] {
        try JSONDecoder().decode([EvalCase].self, from: Data(contentsOf: url))
    }
}

/// Правильный ответ. Для фото и текста: `names` и `grams`. Для этикетки: остальные поля.
struct EvalExpected: Decodable {
    /// Допустимые названия главного блюда.
    var names: [String]?
    /// Вес всей еды с кухонных весов.
    var grams: Decimal?
    var basis: String?
    var kcal: Decimal?
    var proteinG: Decimal?
    var carbsG: Decimal?
    var fatG: Decimal?
}
