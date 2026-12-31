import Foundation

/// Все причины, по которым распознавание не сработало. Таблица в docs/AI_FOOD.md.
/// На каждой есть путь в ручной ввод.
public enum VisionError: Error, Equatable, Sendable {
    case noKey
    case badKey
    case accessDenied
    case dailyLimit(resetsAt: Date)
    case tooFast
    /// Лимит непонятного вида: не обещаем, когда он вернётся.
    case limit
    case unavailable
    case modelGone
    case blocked
    case offline
    case timeout
    case badResponse
    /// Пользователь сам закрыл экран. Показывать нечего.
    case cancelled

    public enum Retry: Sendable {
        case never, byButton
        /// Снимок ждёт в очереди.
        case whenOnline
    }

    public var retry: Retry {
        switch self {
        case .offline, .timeout: .whenOnline
        case .tooFast, .limit, .unavailable, .badResponse: .byButton
        case .noKey, .badKey, .accessDenied, .dailyLimit, .modelGone, .blocked, .cancelled: .never
        }
    }

    public func text(now: Date, timeZone: TimeZone) -> String {
        switch self {
        case .noKey: "Добавь ключ Gemini в настройках"
        case .badKey: "Ключ не подошёл. Новый ключ может заработать через минуту."
        case .accessDenied: "Google не пускает этот проект. Проверь его в AI Studio."
        case .dailyLimit(let resetsAt):
            "Бесплатный лимит на сегодня кончился. Обновится "
                + "\(Self.time(resetsAt, now: now, timeZone: timeZone))."
        case .tooFast: "Слишком много запросов подряд. Подожди минуту."
        case .limit: "Лимит Gemini кончился. Попробуй позже."
        case .unavailable: "Gemini не отвечает. Попробуй ещё раз."
        case .modelGone: "Этой модели больше нет. Выбери другую в настройках."
        case .blocked: "Модель отказалась разбирать запрос"
        case .offline, .timeout: "Нет связи с Gemini"
        case .badResponse: "Не удалось разобрать ответ"
        case .cancelled: "Отменено"
        }
    }

    private static func time(_ date: Date, now: Date, timeZone: TimeZone) -> String {
        let clock = ClockTime(date: date, timeZone: timeZone)
        let isToday =
            DayKey(date: date, timeZone: timeZone) == DayKey(date: now, timeZone: timeZone)
        return isToday ? "в \(clock)" : "завтра в \(clock)"
    }
}
