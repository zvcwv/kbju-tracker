import KBJUCore
import SwiftUI

/// Что изменит файл. До кнопки «Импортировать» дневник не меняется.
struct ImportPreviewView: View {
    let preview: BackupStore.Preview
    let confirm: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if preview.changes.sections.isEmpty {
                        Text("В файле нет записей")
                    }
                    ForEach(preview.changes.sections) { section in
                        LabeledContent(section.title, value: section.text)
                    }
                } header: {
                    Text("Файл от \(preview.madeOn)")
                } footer: {
                    Text(
                        preview.changes.isEmpty
                            ? "Всё это уже есть на телефоне."
                            : "Ничего не удалится. Если запись есть и тут, и в файле, останется та, "
                                + "которую правили позже.")
                }
            }
            .themedForm()
            .navigationTitle("Импорт")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(preview.changes.isEmpty ? "Закрыть" : "Отмена") { dismiss() }
                }
                if !preview.changes.isEmpty {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Импортировать", action: confirm)
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
