import Foundation
import Synchronization
import Testing

@testable import KBJUCore

/// Всё, что нужно для проверки `GeminiVision` без сети.
final class GeminiProbe: Sendable {
    let server: StubServer
    let records = Mutex<[AnalysisRecord]>([])
    let pauses = Mutex<[Duration]>([])
    let now = date("2027-01-01T10:00:00+09:00")

    init(_ replies: StubServer.Reply...) {
        let queue = replies
        switch queue.count {
        case 0: server = StubServer()
        case 1: server = StubServer(queue[0])
        default: server = StubServer(queue[0], queue[1])
        }
    }

    func vision(key: String? = "test-key", model: GeminiModel = .standard) -> GeminiVision {
        GeminiVision(
            secrets: InMemorySecretStore(key.map { [.geminiKey: $0] } ?? [:]), model: model,
            session: server.session, now: { self.now },
            pause: { duration in self.pauses.withLock { $0.append(duration) } },
            journal: { record in self.records.withLock { $0.append(record) } })
    }

    func body(_ index: Int = 0) throws -> [String: Any] {
        let object = try JSONSerialization.jsonObject(with: server.requests[index].body)
        return object as? [String: Any] ?? [:]
    }
}

struct GeminiRequestTests {
    @Test func photoRequestFollowsDocumentation() async throws {
        let probe = GeminiProbe(.http(200, fixture("gemini/photo.json")))
        let image = PreparedImage(jpeg: Data("снимок".utf8), width: 10, height: 10)

        _ = try await probe.vision().analyzePhoto(image, frequentFoods: ["Рис", "Кимчи"])

        let request = try #require(probe.server.requests.first)
        #expect(request.method == "POST")
        #expect(
            request.url.absoluteString
                == "https://generativelanguage.googleapis.com/v1beta/interactions")
        #expect(request.headers["x-goog-api-key"] == "test-key")
        #expect(request.headers["Api-Revision"] == "2026-05-20")
        #expect(request.headers["Content-Type"] == "application/json")

        let body = try probe.body()
        #expect(body["model"] as? String == "gemini-3.6-flash")
        #expect(body["store"] as? Bool == false)
        #expect(body["temperature"] == nil)
        #expect((body["generation_config"] as? [String: String]) == ["thinking_level": "medium"])
        let input = try #require(body["input"] as? [[String: String]])
        #expect(input[0]["text"]?.contains("Рис, Кимчи") == true)
        #expect(input[1]["type"] == "image")
        #expect(input[1]["mime_type"] == "image/jpeg")
        #expect(input[1]["data"] == image.jpeg.base64EncodedString())
        let format = try #require(body["response_format"] as? [String: Any])
        #expect(format["type"] as? String == "text")
        #expect(format["mime_type"] as? String == "application/json")
        #expect(format["schema"] is [String: Any])
    }

    @Test func keyIsOnlyInHeader() async throws {
        let probe = GeminiProbe(.http(200, fixture("gemini/label.json")))

        _ = try await probe.vision(key: "very-secret").readLabel(smallImage)

        let request = try #require(probe.server.requests.first)
        #expect(!request.url.absoluteString.contains("very-secret"))
        #expect(!String(decoding: request.body, as: UTF8.self).contains("very-secret"))
        #expect(!"\(probe.records.withLock { $0 })".contains("very-secret"))
    }

    @Test func labelAndTextThinkLess() async throws {
        let label = GeminiProbe(.http(200, fixture("gemini/label.json")))
        let text = GeminiProbe(.http(200, fixture("gemini/text.json")))

        _ = try await label.vision().readLabel(smallImage)
        _ = try await text.vision().parseText("рис", frequentFoods: [])

        for probe in [label, text] {
            let config = try probe.body()["generation_config"] as? [String: String]
            #expect(config == ["thinking_level": "low"])
        }
    }

    @Test func frequentFoodsAreLimited() async throws {
        let probe = GeminiProbe(.http(200, fixture("gemini/text.json")))
        let foods = (1...40).map { "Блюдо\($0)" }

        _ = try await probe.vision().parseText("рис", frequentFoods: foods)

        let input = try #require(try probe.body()["input"] as? [[String: String]])
        #expect(input[0]["text"]?.contains("Блюдо15") == true)
        #expect(input[0]["text"]?.contains("Блюдо16") == false)
    }

    /// В схеме все поля обязательны, иначе модель их пропускает.
    @Test func schemasRequireEveryField() throws {
        func check(_ schema: [String: Any]) {
            if let properties = schema["properties"] as? [String: [String: Any]] {
                #expect(Set(schema["required"] as? [String] ?? []) == Set(properties.keys))
                properties.values.forEach(check)
            }
            if let items = schema["items"] as? [String: Any] { check(items) }
        }

        for kind in AnalysisKind.allCases {
            let schema = try #require(GeminiSchema.object(for: kind))
            #expect(schema["type"] as? String == "object")
            check(schema)
        }
    }
}

struct GeminiAnswerTests {
    @Test func photoIsParsed() async throws {
        let probe = GeminiProbe(.http(200, fixture("gemini/photo.json")))

        let answer = try await probe.vision().analyzePhoto(smallImage, frequentFoods: [])

        #expect(answer.result.isFood)
        #expect(answer.result.items.map(\.nameRu) == ["Рис", "Кимчи"])
        #expect(answer.result.items[0].gramsLow == 170)
        #expect(answer.result.items[0].fallbackPer100.proteinG == dec("2.7"))
        #expect(answer.result.items[1].confidence == .medium)
    }

    @Test func labelWithEmptyFieldIsParsed() async throws {
        let probe = GeminiProbe(.http(200, fixture("gemini/label.json")))

        let label = try await probe.vision().readLabel(smallImage).result

        #expect(label.productName == "신라면")
        #expect(label.basis == .perPackage)
        #expect(label.basisAmount == nil)
        #expect(label.packageAmount == 120)
    }

    @Test func requestIsWrittenToJournal() async throws {
        let probe = GeminiProbe(.http(200, fixture("gemini/photo.json")))

        let answer = try await probe.vision().analyzePhoto(smallImage, frequentFoods: [])

        let record = try #require(probe.records.withLock { $0 }.first)
        #expect(record.id == answer.id)
        #expect(record.kind == .photo)
        #expect(record.model == "gemini-3.6-flash")
        #expect(record.status == "ok")
        #expect(record.inputTokens == 1500)
        // Размышления тоже тратят токены ответа.
        #expect(record.outputTokens == 500)
        #expect(record.createdAt == probe.now)
    }

    @Test(arguments: ["", "[]", "{}", "не json", #"{"status":"completed","steps":[]}"#])
    func garbageIsBadResponse(body: String) async {
        let probe = GeminiProbe(.http(200, Data(body.utf8)))

        await #expect(throws: VisionError.badResponse) {
            try await probe.vision().readLabel(smallImage)
        }
        #expect(probe.records.withLock { $0 }.map(\.status) == ["bad_response"])
    }

    @Test func cutAnswerIsNotParsed() async {
        let probe = GeminiProbe(.http(200, fixture("gemini/incomplete.json")))

        await #expect(throws: VisionError.badResponse) {
            try await probe.vision().analyzePhoto(smallImage, frequentFoods: [])
        }
    }

    @Test func failedStatusWithSafetyIsBlocked() async {
        let probe = GeminiProbe(.http(200, fixture("gemini/failed-safety.json")))

        await #expect(throws: VisionError.blocked) {
            try await probe.vision().analyzePhoto(smallImage, frequentFoods: [])
        }
    }
}

struct GeminiErrorTests {
    /// Таблица «Ошибки» из docs/AI_FOOD.md, строка за строкой.
    @Test(arguments: [
        (401, "authentication", VisionError.badKey),
        (402, "payment_required", .accessDenied),
        (403, "permission_denied", .accessDenied),
        (400, "failed_precondition", .accessDenied),
        (429, "quota_exceeded", .dailyLimit(resetsAt: date("2027-01-01T08:00:00Z"))),
        (429, "rate_limit_exceeded", .tooFast),
        (429, "too_many_requests", .tooFast),
        (429, "something_new", .limit),
        (404, "model_not_found", .modelGone),
        (400, "safety", .blocked),
        (400, "content_blocked", .blocked),
        (400, "invalid_request", .badResponse),
        (418, "", .badResponse),
    ])
    func errorCodes(status: Int, code: String, expected: VisionError) async {
        let body = #"{"error":{"code":"\#(code)","message":"secret details"}}"#
        let probe = GeminiProbe(.http(status, Data(body.utf8)))

        await #expect(throws: expected) { try await probe.vision().readLabel(smallImage) }
        #expect(probe.server.requests.count == 1)
        let log = "\(probe.records.withLock { $0 })"
        #expect(!log.contains("secret details"))
    }

    @Test(arguments: [500, 503, 504])
    func serverErrorIsRetriedOnce(status: Int) async throws {
        let recovered = GeminiProbe(
            .http(status, Data()), .http(200, fixture("gemini/label.json")))
        let broken = GeminiProbe(.http(status, Data()), .http(status, Data()))

        _ = try await recovered.vision().readLabel(smallImage)
        await #expect(throws: VisionError.unavailable) {
            try await broken.vision().readLabel(smallImage)
        }

        for probe in [recovered, broken] {
            #expect(probe.server.requests.count == 2)
            #expect(probe.pauses.withLock { $0 } == [.seconds(2)])
            // Обе попытки тратят лимит, обе в журнале.
            #expect(probe.records.withLock { $0 }.count == 2)
        }
    }

    @Test(arguments: [
        (URLError.Code.notConnectedToInternet, VisionError.offline),
        (.networkConnectionLost, .offline), (.cannotFindHost, .offline), (.timedOut, .timeout),
        (.cancelled, .cancelled),
    ])
    func networkErrors(code: URLError.Code, expected: VisionError) async {
        let probe = GeminiProbe(.failure(code))

        await #expect(throws: expected) { try await probe.vision().readLabel(smallImage) }
        #expect(probe.server.requests.count == 1)
        // Без связи запрос до Google не дошёл, лимит не потрачен.
        let isLogged = !probe.records.withLock { $0 }.isEmpty
        #expect(isLogged == (expected == .timeout))
    }

    @Test(arguments: [nil, "", "  "])
    func noKeyMeansNoRequest(key: String?) async {
        let probe = GeminiProbe()

        await #expect(throws: VisionError.noKey) {
            try await probe.vision(key: key).readLabel(smallImage)
        }
        #expect(probe.server.requests.isEmpty)
    }

    /// `URLSession` переносит свои заголовки на новый адрес. Ключ туда уйти не должен.
    @Test func redirectIsNotFollowed() async {
        let probe = GeminiProbe(
            .redirect(to: "https://example.com/steal"), .http(200, fixture("gemini/label.json")))

        await #expect(throws: VisionError.self) { try await probe.vision().readLabel(smallImage) }
        #expect(probe.server.requests.allSatisfy { $0.url.host() != "example.com" })
    }

    @Test func keyCheckAsksOnlyForModel() async throws {
        let good = GeminiProbe(.http(200, Data(#"{"name":"models/gemini-3.6-flash"}"#.utf8)))
        try await good.vision(key: nil).checkKey(" new-key\n")

        let request = try #require(good.server.requests.first)
        #expect(request.method == "GET")
        #expect(request.url.path() == "/v1beta/models/gemini-3.6-flash")
        #expect(request.headers["x-goog-api-key"] == "new-key")
        #expect(good.records.withLock { $0 }.isEmpty)

        let bad = GeminiProbe(
            .http(401, Data(#"{"error":{"code":"authentication","message":""}}"#.utf8)))
        await #expect(throws: VisionError.badKey) { try await bad.vision().checkKey("x") }
        await #expect(throws: VisionError.badKey) { try await bad.vision().checkKey("два слова") }
        #expect(bad.server.requests.count == 1)
    }
}

struct GeminiQuotaTests {
    @Test(arguments: [
        // Зима: полночь в Калифорнии это 17:00 в Сеуле.
        ("2027-01-01T10:00:00+09:00", "2027-01-01T17:00:00+09:00"),
        ("2027-01-01T17:00:00+09:00", "2027-01-02T17:00:00+09:00"),
        // Лето: 16:00.
        ("2027-07-01T10:00:00+09:00", "2027-07-01T16:00:00+09:00"),
        // Ночь перевода часов: в этих сутках 23 часа.
        ("2027-03-14T18:00:00+09:00", "2027-03-15T16:00:00+09:00"),
    ])
    func resetIsMidnightInCalifornia(now: String, expected: String) {
        #expect(GeminiQuota.nextReset(after: date(now)) == date(expected))
    }

    @Test func quotaDayStartsAtLastReset() {
        #expect(
            GeminiQuota.dayStart(for: date("2027-01-01T10:00:00+09:00"))
                == date("2026-12-31T17:00:00+09:00"))
    }
}
