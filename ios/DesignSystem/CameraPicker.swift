import AVFoundation
import SwiftUI

/// Системная камера. Снимок в «Фото» не сохраняется.
struct CameraPicker: UIViewControllerRepresentable {
    let onPhoto: (Data) -> Void
    @Environment(\.dismiss) private var dismiss

    static var isAvailable: Bool {
        #if targetEnvironment(simulator)
            // Симулятор показывает камеру, но снимок не делает: экран стал бы тупиком.
            false
        #else
            UIImagePickerController.isSourceTypeAvailable(.camera)
        #endif
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ picker: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate,
        UINavigationControllerDelegate
    {
        private let parent: CameraPicker

        init(_ parent: CameraPicker) {
            self.parent = parent
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            if let image = info[.originalImage] as? UIImage,
                let data = image.jpegData(compressionQuality: 0.9)
            {
                parent.onPhoto(data)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

enum CameraAccess {
    /// Спрашивает разрешение один раз. Дальше iPhone отвечает сам, без окна.
    static func request() async -> Bool {
        await AVCaptureDevice.requestAccess(for: .video)
    }
}

extension View {
    /// Камеру запретили: без объяснения экран остался бы чёрным.
    func cameraDeniedAlert(isPresented: Binding<Bool>) -> some View {
        modifier(CameraDeniedAlert(isPresented: isPresented))
    }
}

private struct CameraDeniedAlert: ViewModifier {
    @Binding var isPresented: Bool
    @Environment(\.openURL) private var openURL

    func body(content: Content) -> some View {
        content.alert("Нет доступа к камере", isPresented: $isPresented) {
            Button("Открыть настройки iPhone") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            Button("Не сейчас", role: .cancel) {}
        } message: {
            Text("Разреши камеру в настройках. Без неё можно выбрать снимок или вписать еду.")
        }
    }
}
