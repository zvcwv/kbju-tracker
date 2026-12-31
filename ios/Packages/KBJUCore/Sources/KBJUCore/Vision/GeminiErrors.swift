import Foundation

/// Переводит ответы Google в `VisionError`. Таблица в docs/AI_FOOD.md.
enum GeminiErrors {
    private static let blockedCodes: Set<String> = [
        "safety", "recitation", "language", "prohibited_content", "spii", "blocklist",
        "content_blocked", "image_safety", "image_prohibited_content",
    ]

    static func error(status: Int, code: String?, now: Date) -> VisionError {
        switch code {
        case "quota_exceeded": return .dailyLimit(resetsAt: GeminiQuota.nextReset(after: now))
        case "rate_limit_exceeded", "too_many_requests": return .tooFast
        case "authentication": return .badKey
        case "permission_denied", "payment_required", "failed_precondition": return .accessDenied
        case "model_not_found": return .modelGone
        case let code? where blockedCodes.contains(code): return .blocked
        default: break
        }
        switch status {
        case 401: return .badKey
        case 402, 403: return .accessDenied
        // Кроме модели, в нашем запросе не найтись нечему.
        case 404: return .modelGone
        case 429: return .limit
        case 500...599: return .unavailable
        default: return .badResponse
        }
    }

    static func error(_ error: any Error) -> VisionError {
        if error is CancellationError { return .cancelled }
        switch (error as? URLError)?.code {
        case .cancelled: return .cancelled
        case .timedOut: return .timeout
        default: return .offline
        }
    }
}

extension VisionError {
    /// Короткий код для журнала. Сообщение от Google туда не пишем.
    var journalStatus: String {
        switch self {
        case .noKey: "no_key"
        case .badKey: "bad_key"
        case .accessDenied: "access_denied"
        case .dailyLimit: "daily_limit"
        case .tooFast: "too_fast"
        case .limit: "limit"
        case .unavailable: "unavailable"
        case .modelGone: "model_gone"
        case .blocked: "blocked"
        case .offline: "offline"
        case .timeout: "timeout"
        case .badResponse: "bad_response"
        case .cancelled: "cancelled"
        }
    }
}
