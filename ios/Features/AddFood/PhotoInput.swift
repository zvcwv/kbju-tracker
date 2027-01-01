import KBJUCore
import PhotosUI
import SwiftUI

/// Снимок с камеры или из галереи. Камера открывается сама: лишнее касание ни к чему.
struct PhotoInput: View {
    let image: PreparedImage?
    let hint: String
    /// Идёт распознавание: снимок пока не заменить, по нему бежит блик.
    let isReading: Bool
    /// Где на экране снимок: отсюда он перелетит на подтверждение.
    let onMove: (CGRect) -> Void
    let onPhoto: (Data) -> Void

    @State private var isCameraOpen = false
    @State private var isDenied = false
    @State private var wasOpened = false
    @State private var picked: PhotosPickerItem?
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        VStack(spacing: 14) {
            if let image, let photo = UIImage(data: image.jpeg) {
                Image(uiImage: photo)
                    .resizable()
                    .scaledToFit()
                    .scanShine(isReading)
                    .clipShape(.rect(cornerRadius: 16))
                    .onGeometryChange(
                        for: CGRect.self, of: { $0.frame(in: .global) }, action: onMove
                    )
                    .frame(maxWidth: .infinity, maxHeight: 280)
                    .accessibilityLabel("Снимок")
            } else {
                Label(hint, systemImage: "camera.viewfinder")
                    .foregroundStyle(Theme.inkSoft)
                    .frame(maxWidth: .infinity, minHeight: 140)
            }
            let buttons =
                textSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
            buttons {
                if CameraPicker.isAvailable {
                    Button(image == nil ? "Снять" : "Переснять", systemImage: "camera") {
                        openCamera()
                    }
                }
                PhotosPicker(selection: $picked, matching: .images) {
                    Label("Из галереи", systemImage: "photo")
                }
                #if targetEnvironment(simulator)
                    Button("Пример") { onPhoto(.samplePhoto) }
                #endif
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .disabled(isReading)
        }
        .onAppear {
            guard CameraPicker.isAvailable, image == nil, !wasOpened else { return }
            wasOpened = true
            openCamera()
        }
        .onChange(of: picked) { _, item in
            guard let item else { return }
            // Иначе тот же снимок второй раз не выбрать.
            picked = nil
            Task {
                // Пустые данные экран объяснит как «Не удалось открыть снимок».
                onPhoto((try? await item.loadTransferable(type: Data.self)) ?? Data())
            }
        }
        .fullScreenCover(isPresented: $isCameraOpen) {
            CameraPicker(onPhoto: onPhoto).ignoresSafeArea()
        }
        .cameraDeniedAlert(isPresented: $isDenied)
    }

    private func openCamera() {
        Task {
            if await CameraAccess.request() { isCameraOpen = true } else { isDenied = true }
        }
    }
}

#if targetEnvironment(simulator)
    extension Data {
        /// Нарисованная тарелка: камеры в симуляторе нет, а экран проверять надо.
        @MainActor fileprivate static var samplePhoto: Data {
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
