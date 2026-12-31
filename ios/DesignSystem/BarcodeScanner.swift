import SwiftUI
import VisionKit

/// Живая камера, которая ищет штрихкод товара. В симуляторе не работает.
struct BarcodeScanner: UIViewControllerRepresentable {
    /// Пока товар ищется, новые коды не нужны.
    let isScanning: Bool
    let onCode: (String) -> Void

    static var isAvailable: Bool { DataScannerViewController.isSupported }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            // Штрихкоды еды: длинный и короткий. QR с рекламой пропускаем.
            recognizedDataTypes: [.barcode(symbologies: [.ean13, .ean8])],
            isHighlightingEnabled: true)
        scanner.delegate = context.coordinator
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        context.coordinator.onCode = onCode
        if isScanning {
            try? scanner.startScanning()
        } else {
            scanner.stopScanning()
        }
    }

    static func dismantleUIViewController(
        _ scanner: DataScannerViewController, coordinator: Coordinator
    ) {
        scanner.stopScanning()
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onCode)
    }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        var onCode: (String) -> Void

        init(_ onCode: @escaping (String) -> Void) {
            self.onCode = onCode
        }

        func dataScanner(
            _ scanner: DataScannerViewController, didAdd addedItems: [RecognizedItem],
            allItems: [RecognizedItem]
        ) {
            for case .barcode(let code) in addedItems {
                if let text = code.payloadStringValue { return onCode(text) }
            }
        }
    }
}
