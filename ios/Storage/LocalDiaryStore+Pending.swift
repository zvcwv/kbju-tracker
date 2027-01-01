import Foundation
import KBJUCore
import SwiftData

/// Снимки, которые ждут связи. В бэкап они не попадают.
extension LocalDiaryStore: PendingPhotoStore {
    func pendingPhotos() throws -> [PendingPhoto] {
        try context.fetch(
            FetchDescriptor<SchemaV1.PendingPhoto>(sortBy: [SortDescriptor(\.createdAt)])
        ).map { try $0.record() }
    }

    func addPending(_ photo: PendingPhoto) throws {
        try commit {
            if let row = try pendingRow(photo.id) { context.delete(row) }
            context.insert(SchemaV1.PendingPhoto(photo))
        }
    }

    func removePending(_ id: UUID) throws {
        try commit {
            if let row = try pendingRow(id) { context.delete(row) }
        }
    }

    func pendingRow(_ id: UUID) throws -> SchemaV1.PendingPhoto? {
        try context.fetch(
            FetchDescriptor<SchemaV1.PendingPhoto>(predicate: #Predicate { $0.id == id })
        ).first
    }
}

extension SchemaV1.PendingPhoto {
    convenience init(_ photo: PendingPhoto) {
        self.init(
            id: photo.id, kind: photo.kind.rawValue, fileName: photo.id.uuidString,
            totalGrams: photo.scaleGrams, createdAt: photo.eatenAt)
    }

    func record() throws -> PendingPhoto {
        guard let kind = PendingPhoto.Kind(rawValue: kind) else {
            throw BrokenRowError(details: "снимок в очереди, вид \(kind)")
        }
        return PendingPhoto(id: id, kind: kind, scaleGrams: totalGrams, eatenAt: createdAt)
    }
}
