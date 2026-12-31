import Foundation

/// Название без регистра, пунктуации и лишних пробелов: «Рис  варёный» и «рис вареный» это одно.
public enum NameKey {
    public static func make(_ name: String) -> String {
        // Корейские слоги приходят и целыми, и разобранными на буквы. Приводим к целым.
        name.precomposedStringWithCompatibilityMapping
            .lowercased()
            .replacingOccurrences(of: "ё", with: "е")
            .split { !$0.isLetter && !$0.isNumber }
            .joined(separator: " ")
    }
}
