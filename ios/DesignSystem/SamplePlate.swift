import UIKit

#if DEBUG || targetEnvironment(simulator)
    extension Data {
        /// Нарисованная тарелка: камеры в симуляторе нет, а экран проверять надо.
        @MainActor static var samplePlate: Data {
            let size = CGSize(width: 900, height: 700)
            return UIGraphicsImageRenderer(size: size).jpegData(withCompressionQuality: 0.8) {
                UIColor.brown.setFill()
                $0.fill(CGRect(origin: .zero, size: size))
                UIColor.white.setFill()
                $0.cgContext.fillEllipse(in: CGRect(x: 150, y: 50, width: 600, height: 600))
                UIColor.systemYellow.setFill()
                $0.cgContext.fillEllipse(in: CGRect(x: 280, y: 180, width: 340, height: 340))
            }
        }
    }
#endif
