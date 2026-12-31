import SwiftUI

/// База не открылась. Файл остаётся на месте: другой копии дневника может не быть.
struct DatabaseErrorView: View {
    let message: String
    let files: [URL]
    let retry: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label("Дневник не открылся", systemImage: "externaldrive.badge.exclamationmark")
        } description: {
            Text("Записи на месте, приложение их не трогало. Не удаляй его с телефона.")
            Text(message).font(.footnote)
        } actions: {
            Button("Попробовать ещё раз", action: retry)
                .buttonStyle(.borderedProminent)
            if !files.isEmpty {
                ShareLink("Сохранить копию файлов", items: files)
            }
        }
        .background(Theme.background)
    }
}

#Preview {
    DatabaseErrorView(message: "Код 1", files: []) {}
}
