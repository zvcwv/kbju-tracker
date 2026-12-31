import Foundation

public enum AnalysisKind: String, Codable, Sendable, CaseIterable {
    case photo, label, text
}

/// Один запрос к модели. Текста еды, снимка и ключа тут нет.
public struct AnalysisRecord: Sendable, Equatable, Identifiable {
    public var id: UUID
    public var kind: AnalysisKind
    public var model: String
    public var promptVersion: String
    /// `ok` или код ошибки.
    public var status: String
    public var inputTokens: Int?
    public var outputTokens: Int?
    public var latencyMs: Int
    public var createdAt: Date

    public init(
        id: UUID, kind: AnalysisKind, model: String, promptVersion: String, status: String,
        inputTokens: Int?, outputTokens: Int?, latencyMs: Int, createdAt: Date
    ) {
        self.id = id
        self.kind = kind
        self.model = model
        self.promptVersion = promptVersion
        self.status = status
        self.inputTokens = inputTokens
        self.outputTokens = outputTokens
        self.latencyMs = latencyMs
        self.createdAt = createdAt
    }
}

/// Журнал запросов к модели. По нему видно, сколько лимита потрачено.
@MainActor
public protocol AnalysisJournal {
    func add(_ record: AnalysisRecord) throws
    /// Запросы за текущие сутки лимита Gemini.
    func requestsToday() throws -> Int
}
