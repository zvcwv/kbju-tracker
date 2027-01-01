import Foundation

/// Чем закончился запрос по снимку из очереди. Лежит рядом со снимком: после перезапуска
/// приложения второй запрос за тот же снимок не нужен.
public enum PendingOutcome: Codable, Sendable, Equatable {
    case photo(Analysis<PhotoResult>)
    case label(Analysis<LabelResult>)
    /// Дневной лимит кончился: до этого времени очередь молчит.
    case paused(until: Date)
    /// Сам не повторяем, причина для пользователя.
    case stopped(String)
}

extension PendingOutcome {
    /// Ответ без еды проверять незачем.
    public init(_ answer: Analysis<PhotoResult>) {
        self = answer.result.items.isEmpty ? .stopped("На снимке не видно еды") : .photo(answer)
    }

    public init(_ answer: Analysis<LabelResult>) {
        self = .label(answer)
    }

    /// Что делать после ошибки. `nil`: снимок ждёт дальше.
    init?(_ error: VisionError, now: Date, timeZone: TimeZone) {
        if case .dailyLimit(let resetsAt) = error {
            self = .paused(until: resetsAt)
        } else if error == .cancelled || error.retry == .whenOnline {
            return nil
        } else {
            self = .stopped(error.text(now: now, timeZone: timeZone))
        }
    }
}
