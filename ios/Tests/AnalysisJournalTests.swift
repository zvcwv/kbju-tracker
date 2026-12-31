import Foundation
import KBJUCore
import Testing

@testable import KBJU

@MainActor
struct AnalysisJournalTests {
    /// Сутки лимита начинаются в 17:00 по Сеулу, а не в полночь.
    @Test func countsRequestsOfCaliforniaDay() throws {
        let clock = TestClock("2027-01-01T18:00:00+09:00")
        let store = try makeStore(clock)
        for text in [
            "2027-01-01T16:59:59+09:00", "2027-01-01T17:00:00+09:00", "2027-01-01T17:30:00+09:00",
        ] {
            try store.add(record(at: text))
        }

        #expect(try store.requestsToday() == 2)
        clock.now = moment("2027-01-02T17:00:00+09:00")
        #expect(try store.requestsToday() == 0)
    }

    @Test func journalIsNotInBackup() throws {
        let store = try makeStore(TestClock())
        try store.add(record(at: "2026-12-31T12:00:00+09:00"))

        let file = String(
            decoding: try BackupCodec.encode(store.makeBackup(appVersion: "0.1.0")),
            as: UTF8.self)
        #expect(!file.contains("gemini"))
    }

    private func record(at text: String) -> AnalysisRecord {
        AnalysisRecord(
            id: UUID(), kind: .photo, model: "gemini-3.6-flash", promptVersion: "1", status: "ok",
            inputTokens: 1500, outputTokens: 500, latencyMs: 2100, createdAt: moment(text))
    }
}
