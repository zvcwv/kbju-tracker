import Foundation

/// Снимок, который ждёт связи. Сама картинка лежит в файле, см. `PhotoFolder`.
public struct PendingPhoto: Sendable, Equatable, Identifiable {
    public enum Kind: String, Sendable {
        case photo, label
    }

    public var id: UUID
    public var kind: Kind
    /// Вес всей еды с кухонных весов.
    public var scaleGrams: Decimal?
    /// Когда съели. Распознать могут и на следующий день, а запись нужна за этот.
    public var eatenAt: Date

    public init(id: UUID, kind: Kind, scaleGrams: Decimal?, eatenAt: Date) {
        self.id = id
        self.kind = kind
        self.scaleGrams = scaleGrams
        self.eatenAt = eatenAt
    }

    /// «Фото еды, 13:20». Если снято в другой день: «Фото еды, 30 декабря, 13:20».
    public func title(now: Date, timeZone: TimeZone) -> String {
        let name = kind == .photo ? "Фото еды" : "Этикетка"
        let day = DayKey(date: eatenAt, timeZone: timeZone)
        let time = ClockTime(date: eatenAt, timeZone: timeZone)
        return day == DayKey(date: now, timeZone: timeZone)
            ? "\(name), \(time)" : "\(name), \(day.title), \(time)"
    }
}

/// Список снимков в базе. Переживает перезапуск приложения.
@MainActor
public protocol PendingPhotoStore {
    /// Сначала старые.
    func pendingPhotos() throws -> [PendingPhoto]
    /// Снимок с тем же `id` заменяется.
    func addPending(_ photo: PendingPhoto) throws
    /// Снимка уже нет: ошибки тоже нет.
    func removePending(_ id: UUID) throws
}
