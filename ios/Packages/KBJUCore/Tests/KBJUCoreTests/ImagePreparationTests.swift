import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers

@testable import KBJUCore

struct ImagePreparationTests {
    @Test func bigPhotoIsShrunkTo1280() throws {
        let image = try ImagePreparation.prepare(photo(width: 4032, height: 3024))

        #expect(image.width == 1280)
        #expect(image.height == 960)
        let properties = try metadata(of: image.jpeg)
        #expect(properties[kCGImagePropertyPixelWidth] as? Int == 1280)
        #expect(image.jpeg.count < 1_500_000)
    }

    @Test func smallPhotoIsNotEnlarged() throws {
        let image = try ImagePreparation.prepare(photo(width: 300, height: 200))

        #expect(image.width == 300)
        #expect(image.height == 200)
    }

    @Test func savedPhotoIsReadBackUnchanged() throws {
        let image = try ImagePreparation.prepare(photo(width: 300, height: 200))

        #expect(PreparedImage(saved: image.jpeg) == image)
        #expect(PreparedImage(saved: Data("не картинка".utf8)) == nil)
    }

    /// Телефон хранит снимок боком и пишет поворот в EXIF. После очистки EXIF поворот
    /// должен быть уже в самой картинке.
    @Test func rotationIsApplied() throws {
        let image = try ImagePreparation.prepare(photo(width: 400, height: 300, orientation: 6))

        #expect(image.width == 300)
        #expect(image.height == 400)
        let orientation = try metadata(of: image.jpeg)[kCGImagePropertyOrientation] as? Int
        #expect(orientation == nil || orientation == 1)
    }

    @Test func locationAndCameraAreRemoved() throws {
        let original = photo(width: 400, height: 300)
        let before = try metadata(of: original)
        try #require(before[kCGImagePropertyGPSDictionary] != nil)

        let after = try metadata(of: ImagePreparation.prepare(original).jpeg)

        #expect(after[kCGImagePropertyGPSDictionary] == nil)
        let exif = after[kCGImagePropertyExifDictionary] as? [CFString: Any] ?? [:]
        #expect(exif[kCGImagePropertyExifDateTimeOriginal] == nil)
        let tiff = after[kCGImagePropertyTIFFDictionary] as? [CFString: Any] ?? [:]
        #expect(tiff[kCGImagePropertyTIFFModel] == nil)
    }

    @Test(arguments: [Data(), Data("не картинка".utf8)])
    func garbageIsRejected(data: Data) {
        #expect(throws: ImagePreparation.Failure.self) { try ImagePreparation.prepare(data) }
    }

    private func metadata(of data: Data) throws -> [CFString: Any] {
        let source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
        return CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] ?? [:]
    }

    /// JPEG с геометкой, датой и моделью камеры, как с телефона.
    private func photo(width: Int, height: Int, orientation: Int = 1) -> Data {
        let data = NSMutableData()
        guard
            let context = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue),
            let destination = CGImageDestinationCreateWithData(
                data, UTType.jpeg.identifier as CFString, 1, nil)
        else { fatalError("Не удалось нарисовать снимок") }
        context.setFillColor(CGColor(red: 1, green: 0.5, blue: 0.2, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height / 2))
        guard let image = context.makeImage() else { fatalError("Нет картинки") }
        let properties: [CFString: Any] = [
            kCGImagePropertyOrientation: orientation,
            kCGImagePropertyGPSDictionary: [
                kCGImagePropertyGPSLatitude: 37.56, kCGImagePropertyGPSLatitudeRef: "N",
                kCGImagePropertyGPSLongitude: 126.97, kCGImagePropertyGPSLongitudeRef: "E",
            ],
            kCGImagePropertyExifDictionary: [
                kCGImagePropertyExifDateTimeOriginal: "2027:01:01 10:00:00"
            ],
            kCGImagePropertyTIFFDictionary: [kCGImagePropertyTIFFModel: "iPhone"],
        ]
        CGImageDestinationAddImage(destination, image, properties as CFDictionary)
        CGImageDestinationFinalize(destination)
        return data as Data
    }
}
