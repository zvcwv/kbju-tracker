import Foundation
import Testing

@testable import KBJUCore

struct PendingOutcomeTests {
    private let now = Date(timeIntervalSince1970: 1_798_713_000)

    private func outcome(after error: VisionError) -> PendingOutcome? {
        PendingOutcome(error, now: now, timeZone: .gmt)
    }

    @Test func connectionErrorsKeepThePhotoWaiting() {
        #expect(outcome(after: .offline) == nil)
        #expect(outcome(after: .timeout) == nil)
        // Приложение закрыли посреди запроса.
        #expect(outcome(after: .cancelled) == nil)
    }

    @Test func dailyLimitPausesUntilReset() {
        let reset = now.addingTimeInterval(3600)
        #expect(outcome(after: .dailyLimit(resetsAt: reset)) == .paused(until: reset))
    }

    @Test(arguments: [
        VisionError.noKey, .badKey, .accessDenied, .tooFast, .limit, .unavailable, .modelGone,
        .blocked, .badResponse,
    ])
    func otherErrorsStopWithAReason(error: VisionError) {
        #expect(outcome(after: error) == .stopped(error.text(now: now, timeZone: .gmt)))
    }

    @Test(arguments: [
        PendingOutcome.photo(Analysis(id: UUID(), result: .sample)),
        .label(Analysis(id: UUID(), result: .sample)),
        .paused(until: Date(timeIntervalSince1970: 1_798_713_000)), .stopped("Причина"),
    ])
    func fileGivesBackTheSame(outcome: PendingOutcome) throws {
        let data = try JSONEncoder().encode(outcome)
        #expect(try JSONDecoder().decode(PendingOutcome.self, from: data) == outcome)
    }
}
