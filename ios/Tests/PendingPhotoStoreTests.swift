import Foundation
import KBJUCore
import SwiftData
import Testing

@testable import KBJU

@MainActor
struct PendingPhotoStoreTests {
    private let clock = TestClock()

    private func photo(
        _ kind: PendingPhoto.Kind = .photo, grams: Decimal? = nil,
        at time: String = "2026-12-31T12:30:00+09:00"
    ) -> PendingPhoto {
        PendingPhoto(id: UUID(), kind: kind, scaleGrams: grams, eatenAt: moment(time))
    }

    /// Тот же файл базы, открытый заново: как после перезапуска приложения.
    @Test func queueSurvivesReopeningOldestFirst() throws {
        let url = try temporaryDatabaseURL()
        let late = photo(.label)
        let early = photo(grams: Decimal(string: "412.5"), at: "2026-12-30T08:00:00+09:00")
        do {
            let store = try makeStore(clock, container: DiaryDatabase.open(at: url))
            try store.addPending(late)
            try store.addPending(early)
        }

        let store = try makeStore(clock, container: DiaryDatabase.open(at: url))
        #expect(try store.pendingPhotos() == [early, late])
    }

    @Test func samePhotoIsReplacedNotDoubled() throws {
        let store = try makeStore(clock)
        var photo = photo()
        try store.addPending(photo)
        photo.scaleGrams = 300
        try store.addPending(photo)
        #expect(try store.pendingPhotos() == [photo])

        try store.removePending(photo.id)
        // Второе удаление ничего не ломает.
        try store.removePending(photo.id)
        #expect(try store.pendingPhotos().isEmpty)
    }

    @Test func confirmedFoodLeavesTheQueueInOneStep() throws {
        let store = try makeStore(clock)
        let eaten = photo()
        let other = photo(.label)
        try store.addPending(eaten)
        try store.addPending(other)
        let food = ConfirmedFood(suggestion: nil, draft: riceDraft())

        // Запись не прошла: снимок остаётся.
        #expect(throws: (any Error).self) {
            try store.confirm(
                [food, ConfirmedFood(suggestion: nil, draft: riceDraft(grams: 0))],
                pending: eaten.id)
        }
        #expect(try store.pendingPhotos().count == 2)
        #expect(try !store.hasEntries())

        try store.confirm([food], pending: eaten.id)
        #expect(try store.pendingPhotos() == [other])
        #expect(try store.day(dayKey("2026-12-31")).entries.count == 1)
    }

    @Test func backupHasNoPhotos() throws {
        let store = try makeStore(clock)
        let empty = try store.makeBackup(appVersion: "1")
        let photo = photo()
        try store.addPending(photo)

        let backup = try store.makeBackup(appVersion: "1")
        #expect(backup == empty)
        let text = String(decoding: try BackupCodec.encode(backup), as: UTF8.self)
        #expect(!text.contains(photo.id.uuidString))
    }
}
