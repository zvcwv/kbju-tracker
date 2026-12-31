import Foundation
import KBJUCore
import SwiftData

extension LocalDiaryStore: AnalysisJournal {
    func add(_ record: AnalysisRecord) throws {
        try commit {
            context.insert(
                SchemaV1.AnalysisLog(
                    id: record.id, kind: record.kind.rawValue, model: record.model,
                    promptVersion: record.promptVersion, status: record.status,
                    inputTokens: record.inputTokens, outputTokens: record.outputTokens,
                    latencyMs: record.latencyMs, createdAt: record.createdAt))
        }
    }

    func requestsToday() throws -> Int {
        let start = GeminiQuota.dayStart(for: now())
        let end = GeminiQuota.nextReset(after: now())
        return try context.fetchCount(
            FetchDescriptor<SchemaV1.AnalysisLog>(
                predicate: #Predicate { $0.createdAt >= start && $0.createdAt < end }))
    }
}
