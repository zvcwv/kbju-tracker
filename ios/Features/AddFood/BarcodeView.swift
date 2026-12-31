import KBJUCore
import SwiftUI

/// Штрихкод: камера и поле для цифр, если камера не читает.
struct BarcodeView: View {
    private let flow: AddFlow
    @State private var store: BarcodeStore
    @State private var hasCamera = false
    @State private var isDenied = false
    @FocusState private var isEditing: Bool

    init(_ flow: AddFlow) {
        self.flow = flow
        _store = State(initialValue: BarcodeStore(flow.dependencies))
    }

    var body: some View {
        Form {
            if hasCamera {
                Section {
                    BarcodeScanner(isScanning: store.state == .waiting && flow.path.isEmpty) {
                        find($0)
                    }
                    .frame(height: 260)
                    .listRowInsets(EdgeInsets())
                    .accessibilityLabel("Камера ищет штрихкод")
                }
            }
            Section("Код цифрами") {
                TextField("8801043014809", text: $store.digits)
                    .keyboardType(.numberPad)
                    .monospacedDigit()
                    .focused($isEditing)
                    .accessibilityLabel("Цифры под штрихкодом")
                Button("Найти") { find(store.digits) }
                    .disabled(store.digits.isEmpty)
            }
            Section {
                status
                Button("Ввести вручную") { flow.enterManually() }
            }
        }
        .themedForm()
        .navigationTitle("Штрихкод")
        .keyboardDoneButton($isEditing)
        .task {
            guard BarcodeScanner.isAvailable, !hasCamera else { return }
            hasCamera = await CameraAccess.request()
            isDenied = !hasCamera
        }
        .cameraDeniedAlert(isPresented: $isDenied)
    }

    @ViewBuilder private var status: some View {
        switch store.state {
        case .waiting:
            EmptyView()
        case .searching:
            HStack(spacing: 10) {
                ProgressView()
                Text("Ищу товар…")
            }
        case .wrongCode:
            Label("Такого кода не бывает. Проверь цифры.", systemImage: "info.circle")
            scanAgain
        case .needsLabel(let code, let text):
            Label(text, systemImage: "info.circle")
            Button("Сфотографировать этикетку") { flow.path.append(.label(code)) }
            scanAgain
        case .failed(let code, let text):
            Label(text, systemImage: "info.circle")
            Button("Попробовать ещё раз") { find(code.digits) }
        }
    }

    @ViewBuilder private var scanAgain: some View {
        if hasCamera { Button("Сканировать другой", action: store.scanAgain) }
    }

    private func find(_ text: String) {
        isEditing = false
        flow.run {
            if let food = await store.find(text) { flow.review([food]) }
        }
    }
}
