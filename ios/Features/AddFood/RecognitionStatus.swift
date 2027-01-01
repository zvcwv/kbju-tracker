import SwiftUI

/// Ход запроса и ошибка. Лимит это не авария, поэтому без красного.
struct RecognitionStatus: View {
    let state: RecognitionState
    let retry: () -> Void
    let openSettings: () -> Void
    /// `nil`: ждать нечего, у текста очереди нет.
    var postpone: (() -> Void)?

    var body: some View {
        content
            .onChange(of: state) { _, state in
                // Экран почти не меняется, поэтому для VoiceOver это надо сказать.
                switch state {
                case .idle: break
                case .running: AccessibilityNotification.Announcement("Распознаю").post()
                case .failed(let failure):
                    AccessibilityNotification.Announcement(failure.text).post()
                }
            }
    }

    @ViewBuilder private var content: some View {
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
            case .connection:
                if let postpone { Button("Распознать, когда появится связь", action: postpone) }
                Button("Попробовать ещё раз", action: retry)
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
        // Кнопка висит над клавиатурой и без отступа закрывает вес и «Записать».
        .safeAreaPadding(.bottom, isEditing.wrappedValue ? 52 : 0)
    }
}
