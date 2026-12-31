import Foundation
import Testing

@testable import KBJUCore

let smallImage = PreparedImage(jpeg: Data([0xFF, 0xD8]), width: 1, height: 1)

struct FakeVisionTests {
    @Test func returnsPreparedAnswers() async throws {
        let vision = FakeVision()

        #expect(try await vision.analyzePhoto(smallImage, frequentFoods: []).result.isFood)
        #expect(try await vision.readLabel(smallImage).result.basis == .per100)
        #expect(
            try await vision.parseText("рис", frequentFoods: []).result.items.isEmpty == false)
    }

    @Test func canFail() async {
        let vision = FakeVision(error: .tooFast)

        await #expect(throws: VisionError.tooFast) {
            try await vision.parseText("рис", frequentFoods: [])
        }
    }
}

struct VisionErrorTests {
    private let now = date("2027-01-01T10:00:00+09:00")
    private let all: [VisionError] = [
        .noKey, .badKey, .accessDenied, .dailyLimit(resetsAt: date("2027-01-01T17:00:00+09:00")),
        .tooFast, .limit, .unavailable, .modelGone, .blocked, .offline, .timeout, .badResponse,
        .cancelled,
    ]

    @Test func everyErrorHasText() {
        for error in all {
            #expect(!error.text(now: now, timeZone: seoul).isEmpty)
        }
    }

    @Test func dailyLimitShowsLocalTime() {
        let today = VisionError.dailyLimit(resetsAt: date("2027-01-01T17:00:00+09:00"))
        let tomorrow = VisionError.dailyLimit(resetsAt: date("2027-01-02T17:00:00+09:00"))

        #expect(
            today.text(now: now, timeZone: seoul)
                == "Бесплатный лимит на сегодня кончился. Обновится в 17:00.")
        #expect(
            tomorrow.text(now: now, timeZone: seoul)
                == "Бесплатный лимит на сегодня кончился. Обновится завтра в 17:00.")
    }

    @Test func keyAndModelProblemsAreFixedInSettings() {
        #expect(VisionError.noKey.isFixedInSettings)
        #expect(VisionError.modelGone.isFixedInSettings)
        #expect(!VisionError.dailyLimit(resetsAt: now).isFixedInSettings)
        #expect(!VisionError.offline.isFixedInSettings)
    }

    @Test func retryRules() {
        #expect(VisionError.offline.retry == .whenOnline)
        #expect(VisionError.timeout.retry == .whenOnline)
        #expect(VisionError.tooFast.retry == .byButton)
        #expect(VisionError.dailyLimit(resetsAt: now).retry == .never)
        #expect(VisionError.noKey.retry == .never)
    }
}
