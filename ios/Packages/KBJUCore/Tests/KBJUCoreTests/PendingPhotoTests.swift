import Foundation
import Testing

@testable import KBJUCore

struct PendingPhotoTests {
    private let seoul = TimeZone(identifier: "Asia/Seoul") ?? .gmt
    /// 31.12.2026, 19:30 в Сеуле.
    private let now = Date(timeIntervalSince1970: 1_798_713_000)

    @Test func titleNamesTheDayOnlyWhenItIsNotToday() {
        var photo = PendingPhoto(id: UUID(), kind: .photo, scaleGrams: nil, eatenAt: now)
        #expect(photo.title(now: now, timeZone: seoul) == "Фото еды, 19:30")

        photo.kind = .label
        photo.eatenAt = now.addingTimeInterval(-86_400)
        #expect(photo.title(now: now, timeZone: seoul) == "Этикетка, 30 декабря, 19:30")
    }
}
