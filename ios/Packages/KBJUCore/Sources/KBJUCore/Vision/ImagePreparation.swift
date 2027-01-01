import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Готовит снимок к отправке. Картинка рисуется заново, поэтому геометка, дата и модель
/// телефона в новый файл не попадают.
public enum ImagePreparation {
    public static let maxSide = 1280

    public enum Failure: Error, Equatable {
        case notAnImage
    }

    public static func prepare(_ data: Data) throws(Failure) -> PreparedImage {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: maxSide,
            // Поворот из EXIF применяется к самой картинке.
            kCGImageSourceCreateThumbnailWithTransform: true,
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
            let small = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
            let clean = redraw(small), let jpeg = encode(clean)
        else { throw .notAnImage }
        return PreparedImage(jpeg: jpeg, width: clean.width, height: clean.height)
    }

    /// Белый фон: у прозрачной картинки в JPEG он иначе стал бы чёрным.
    private static func redraw(_ image: CGImage) -> CGImage? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil, width: image.width, height: image.height, bitsPerComponent: 8,
                bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        else { return nil }
        let area = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(area)
        context.draw(image, in: area)
        return context.makeImage()
    }

    private static func encode(_ image: CGImage) -> Data? {
        let data = NSMutableData()
        guard
            let destination = CGImageDestinationCreateWithData(
                data, UTType.jpeg.identifier as CFString, 1, nil)
        else { return nil }
        let options = [kCGImageDestinationLossyCompressionQuality: 0.8]
        CGImageDestinationAddImage(destination, image, options as CFDictionary)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }
}

extension PreparedImage {
    /// Снимок, который уже готовили и сохранили в файл. Второй раз не сжимается.
    /// `nil`: файл испорчен.
    public init?(saved jpeg: Data) {
        guard let source = CGImageSourceCreateWithData(jpeg as CFData, nil),
            let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { return nil }
        self.init(jpeg: jpeg, width: image.width, height: image.height)
    }
}
