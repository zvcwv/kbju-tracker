import KBJUCore
import SwiftUI

/// Фото порции: снимок, вес с весов, «Распознать».
struct PhotoView: View {
    private let flow: AddFlow
    @State private var store: PhotoStore
    @FocusState private var isEditing: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(_ flow: AddFlow) {
        self.flow = flow
        _store = State(initialValue: PhotoStore(flow.dependencies, queued: flow.queued))
    }

    var body: some View {
        Form {
            Section {
                PhotoInput(
                    image: store.image, hint: "Сними тарелку сверху",
                    isReading: store.state == .running,
                    onMove: { flow.photoFrame = $0 }
                ) { data in
                    flow.run { await store.use(data) }
                }
            }
            if store.image != nil {
                Section {
                    NumberField(title: "Вес с весов", unit: "г", text: $store.scaleWeight)
                        .focused($isEditing)
                } footer: {
                    Text("Необязательно. Вес всей еды без тарелки: с ним цифры точнее.")
                }
            }
            Section {
                if store.image != nil {
                    Button("Распознать", action: analyze)
                        .disabled(store.state == .running)
                }
                RecognitionStatus(
                    state: store.state, retry: analyze,
                    openSettings: { flow.path.append(.settings) },
                    postpone: postpone)
                Button("Ввести вручную") { flow.enterManually(amount: store.scaleWeight) }
                DeleteQueuedButton(flow: flow)
            }
        }
        .themedForm()
        .navigationTitle("Фото еды")
        .keyboardDoneButton($isEditing)
        .onAppear {
            if flow.takesReadyAnswer() { analyze() }
        }
    }

    private func postpone() {
        guard let image = store.image else { return }
        flow.postpone(image, .photo, scaleGrams: store.scaleGrams)
    }

    private func analyze() {
        isEditing = false
        flow.run {
            guard let foods = await store.analyze() else { return }
            // Экран не выезжает сбоку: вместо него летит снимок.
            withTransaction(\.disablesAnimations, !reduceMotion) {
                flow.review(foods, photo: store.image)
            }
        }
    }
}
