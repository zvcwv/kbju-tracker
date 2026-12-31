import Foundation

/// `FoodVision` через Gemini Interactions API. Формат описан в docs/AI_FOOD.md.
public struct GeminiVision: FoodVision {
    private static let host = "https://generativelanguage.googleapis.com/v1beta"

    private let secrets: any SecretStore
    private let model: GeminiModel
    private let session: URLSession
    private let now: @Sendable () -> Date
    private let pause: @Sendable (Duration) async throws -> Void
    private let journal: @Sendable (AnalysisRecord) async -> Void

    public init(
        secrets: any SecretStore, model: GeminiModel, session: URLSession = GeminiVision.session(),
        now: @escaping @Sendable () -> Date,
        pause: @escaping @Sendable (Duration) async throws -> Void = {
            try await Task.sleep(for: $0)
        },
        journal: @escaping @Sendable (AnalysisRecord) async -> Void
    ) {
        self.secrets = secrets
        self.model = model
        self.session = session
        self.now = now
        self.pause = pause
        self.journal = journal
    }

    /// Без кэша на диске: снимки и ответы не должны там оставаться.
    public static func session() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 40
        configuration.timeoutIntervalForResource = 40
        return URLSession(configuration: configuration)
    }

    public func analyzePhoto(
        _ image: PreparedImage, frequentFoods: [String]
    ) async throws(VisionError) -> Analysis<PhotoResult> {
        try await analyze(
            .photo, input: [text(GeminiPrompt.frequentFoods(frequentFoods)), jpeg(image)])
    }

    public func readLabel(
        _ image: PreparedImage
    ) async throws(VisionError) -> Analysis<LabelResult> {
        try await analyze(.label, input: [text("Nutrition label:"), jpeg(image)])
    }

    public func parseText(
        _ message: String, frequentFoods: [String]
    ) async throws(VisionError) -> Analysis<TextResult> {
        let message = message.trimmingCharacters(in: .whitespacesAndNewlines)
        // Пустой запрос только потратил бы лимит.
        if message.isEmpty { return Analysis(id: UUID(), result: TextResult(items: [])) }
        let cut = message.prefix(GeminiPrompt.maxMessageLength)
        return try await analyze(
            .text,
            input: [text(GeminiPrompt.frequentFoods(frequentFoods)), text("Message: \(cut)")])
    }

    /// Кнопка «Проверить» в настройках. Спрашивает описание модели, еду не распознаёт.
    public func checkKey(_ text: String) async throws(VisionError) {
        guard let key = GeminiKey.cleaned(text) else { throw .badKey }
        let request = try request(path: "models/\(model.rawValue)", key: key)
        let (data, status) = try await load(request)
        guard status == 200 else { throw error(status: status, data: data) }
    }

    // MARK: - Запрос

    private func text(_ text: String) -> [String: String] {
        ["type": "text", "text": text]
    }

    private func jpeg(_ image: PreparedImage) -> [String: String] {
        ["type": "image", "mime_type": "image/jpeg", "data": image.jpeg.base64EncodedString()]
    }

    private func analyze<Result: CheckedResult>(
        _ kind: AnalysisKind, input: [[String: String]]
    ) async throws(VisionError) -> Analysis<Result> {
        guard let stored = try? secrets.read(.geminiKey), let key = GeminiKey.cleaned(stored)
        else { throw .noKey }
        guard let schema = GeminiSchema.object(for: kind) else { throw .badResponse }

        var request = try request(path: "interactions", key: key)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: [
            "model": model.rawValue,
            // По умолчанию Google хранит запросы, нам это не нужно.
            "store": false,
            "system_instruction": GeminiPrompt.instructions(for: kind),
            "input": input,
            "generation_config": ["thinking_level": GeminiPrompt.thinkingLevel(for: kind)],
            "response_format": [
                "type": "text", "mime_type": "application/json", "schema": schema,
            ],
        ])

        do {
            return try await send(request, kind)
        } catch .unavailable {
            // Перегрузка часто проходит за секунды. Повтор один: каждый тратит лимит.
            do { try await pause(.seconds(2)) } catch { throw .cancelled }
            return try await send(request, kind)
        }
    }

    private func request(path: String, key: String) throws(VisionError) -> URLRequest {
        guard let url = URL(string: "\(Self.host)/\(path)") else { throw .badResponse }
        var request = URLRequest(url: url)
        request.setValue(key, forHTTPHeaderField: "x-goog-api-key")
        request.setValue("2026-05-20", forHTTPHeaderField: "Api-Revision")
        return request
    }

    private func load(_ request: URLRequest) async throws(VisionError) -> (Data, Int) {
        do {
            let (data, response) = try await session.data(for: request, delegate: NoRedirects())
            return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
        } catch {
            throw GeminiErrors.error(error)
        }
    }

    // MARK: - Ответ

    /// Одна попытка и одна строка в журнале.
    private func send<Result: CheckedResult>(
        _ request: URLRequest, _ kind: AnalysisKind
    ) async throws(VisionError) -> Analysis<Result> {
        let id = UUID()
        let start = now()
        var usage: Envelope.Usage?
        var failure: VisionError?
        var result: Result?

        do throws(VisionError) {
            let (data, status) = try await load(request)
            guard status == 200 else { throw error(status: status, data: data) }
            guard let envelope = try? Self.decoder.decode(Envelope.self, from: data) else {
                throw .badResponse
            }
            usage = envelope.usage
            result = try parse(envelope)
        } catch {
            failure = error
        }

        // Без связи запрос до Google не дошёл и лимит не потратил.
        if failure != .offline && failure != .cancelled {
            await journal(
                AnalysisRecord(
                    id: id, kind: kind, model: model.rawValue,
                    promptVersion: GeminiPrompt.version, status: failure?.journalStatus ?? "ok",
                    inputTokens: usage?.totalInputTokens, outputTokens: usage?.outputTokens,
                    latencyMs: Int(now().timeIntervalSince(start) * 1000), createdAt: start))
        }
        guard let result else { throw failure ?? .badResponse }
        return Analysis(id: id, result: result)
    }

    private func parse<Result: CheckedResult>(_ envelope: Envelope) throws(VisionError) -> Result {
        if let code = envelope.errors?.first?.code {
            throw GeminiErrors.error(status: 0, code: code, now: now())
        }
        // `incomplete` значит, что JSON обрезан.
        guard envelope.status == "completed",
            let output = envelope.steps?.last(where: { $0.type == "model_output" }),
            let text = output.content?.filter({ $0.type == "text" }).compactMap(\.text).joined(),
            let result = try? Self.decoder.decode(Result.self, from: Data(text.utf8))
        else { throw .badResponse }
        return try result.checked()
    }

    private func error(status: Int, data: Data) -> VisionError {
        let code = (try? JSONDecoder().decode(ErrorBody.self, from: data))?.error.code
        return GeminiErrors.error(status: status, code: code, now: now())
    }

    private static let decoder = {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }()

    private struct Envelope: Decodable {
        struct Step: Decodable {
            let type: String
            let content: [Content]?
        }
        struct Content: Decodable {
            let type: String
            let text: String?
        }
        struct Usage: Decodable {
            let totalInputTokens: Int?
            let totalOutputTokens: Int?
            let totalThoughtTokens: Int?

            /// Размышления оплачиваются и считаются как ответ.
            var outputTokens: Int? {
                totalOutputTokens.map { $0 + (totalThoughtTokens ?? 0) }
            }
        }

        let status: String
        let steps: [Step]?
        let usage: Usage?
        let errors: [ErrorBody.Details]?
    }

    private struct ErrorBody: Decodable {
        struct Details: Decodable {
            let code: String?
        }
        let error: Details
    }
}

/// `URLSession` при переадресации переносит наши заголовки на новый адрес, а в них ключ.
private final class NoRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession, task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest
    ) async -> URLRequest? {
        nil
    }
}
