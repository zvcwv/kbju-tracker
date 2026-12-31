import SwiftUI

/// Ход запроса и ошибка. Лимит это не авария, поэтому без красного.
struct RecognitionStatus: View {
    let state: RecognitionState
    let retry: () -> Void
    let openSettings: () -> Void

    var body: some View {
        switch state {
        case .idle:
            EmptyView()
        case .running:
            HStack(spacing: 10) {
                ProgressView()
                Text("Распознаю…")
            }
        case .failed(let failure):
            Label(failure.text, systemImage: "info.circle")
            switch failure.fix {
            case .settings: Button("Открыть настройки", action: openSettings)
            case .retry: Button("Попробовать ещё раз", action: retry)
            case nil: EmptyView()
            }
        }
    }
}

extension View {
    /// Кнопка над клавиатурой: у цифровой нет своей кнопки закрытия.
    func keyboardDoneButton(_ isEditing: FocusState<Bool>.Binding) -> some View {
        toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Скрыть", systemImage: "keyboard.chevron.compact.down") {
                    isEditing.wrappedValue = false
                }
            }
        }
    }
}
