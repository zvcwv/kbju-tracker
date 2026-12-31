import Foundation

public enum SecretName: String, Sendable {
    case geminiKey = "gemini-api-key"
}

/// Хранилище секретов. Значение никогда не пишем в лог, базу и бэкап.
public protocol SecretStore: Sendable {
    func read(_ name: SecretName) throws -> String?
    func save(_ value: String, for name: SecretName) throws
    /// Секрета уже нет: это не ошибка.
    func delete(_ name: SecretName) throws
}

/// Для тестов и превью. После закрытия приложения ничего не остаётся.
public final class InMemorySecretStore: SecretStore, @unchecked Sendable {
    // @unchecked: доступ к словарю закрыт замком.
    private let lock = NSLock()
    private var values: [SecretName: String]

    public init(_ values: [SecretName: String] = [:]) {
        self.values = values
    }

    public func read(_ name: SecretName) -> String? {
        lock.withLock { values[name] }
    }

    public func save(_ value: String, for name: SecretName) {
        lock.withLock { values[name] = value }
    }

    public func delete(_ name: SecretName) {
        lock.withLock { values[name] = nil }
    }
}

public enum GeminiKey {
    /// Убирает пробелы по краям после вставки. `nil`: это не похоже на ключ.
    /// Перевод строки внутри нельзя пускать в HTTP-заголовок.
    public static func cleaned(_ text: String) -> String? {
        let key = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let isPlain = key.utf8.allSatisfy { (0x21...0x7E).contains($0) }
        return key.isEmpty || !isPlain ? nil : key
    }

    public static func masked(_ key: String) -> String {
        "••••" + (key.count > 8 ? String(key.suffix(4)) : "")
    }
}
