import Foundation
import Testing

@testable import KBJUCore

struct PhotoFolderTests {
    private let url = FileManager.default.temporaryDirectory
        .appending(path: "kbju-photos-\(UUID().uuidString)")
    private let id = UUID()

    @Test func photoAndOutcomeAreReadBack() throws {
        let folder = PhotoFolder(url)
        #expect(folder.image(id) == nil)
        #expect(folder.outcome(id) == nil)

        let image = try tinyPhoto()
        try folder.save(image, for: id)
        try folder.save(.stopped("Причина"), for: id)
        // Как после перезапуска: другая переменная, та же папка.
        #expect(PhotoFolder(url).image(id) == image)
        #expect(PhotoFolder(url).outcome(id) == .stopped("Причина"))

        try folder.save(nil, for: id)
        #expect(folder.outcome(id) == nil)
    }

    @Test func onlyAbandonedPhotosAreRemoved() throws {
        let folder = PhotoFolder(url)
        let old = UUID()
        for photo in [id, old] {
            try folder.save(tinyPhoto(), for: photo)
            try folder.save(.stopped("Причина"), for: photo)
        }
        let stranger = url.appending(path: "заметка.json")
        try Data("чужое".utf8).write(to: stranger)

        folder.removeAll(except: [id])

        #expect(folder.image(id) != nil)
        #expect(folder.outcome(id) != nil)
        #expect(folder.image(old) == nil)
        #expect(folder.outcome(old) == nil)
        #expect(try Data(contentsOf: stranger) == Data("чужое".utf8))
    }
}

/// Настоящая картинка 2×2 точки: папка проверяет, что файл открывается.
func tinyPhoto() throws -> PreparedImage {
    let png = Data(
        base64Encoded:
            "iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAEElEQVR4nGP432AERAwQCgAyngbFLA2wcgAAAABJRU5ErkJggg=="
    )
    return try ImagePreparation.prepare(#require(png))
}
