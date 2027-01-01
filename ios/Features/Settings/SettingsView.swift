import SwiftUI

struct SettingsView: View {
    let dependencies: Dependencies
    @State private var store: SettingsStore
    @State private var backup: BackupStore
    @State private var isImporting = false

    init(_ dependencies: Dependencies) {
        self.dependencies = dependencies
        _store = State(initialValue: SettingsStore(dependencies))
        _backup = State(initialValue: BackupStore(dependencies))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ScreenTitle("Настройки")
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                }
                Section {
                    NavigationLink {
                        GoalView(dependencies)
                    } label: {
                        row("Цели", store.goalText)
                    }
                    NavigationLink {
                        GeminiView(dependencies)
                    } label: {
                        row("Распознавание", store.keyText)
                    }
                    if let error = store.error {
                        Label(error, systemImage: "exclamationmark.circle")
                    }
                }
                backupSection
                aboutSection
            }
            .themedForm()
            .navigationTitle("Настройки")
            .toolbar(.hidden, for: .navigationBar)
            .onAppear(perform: load)
        }
        .fileExporter(
            isPresented: Binding(
                get: { backup.exported != nil }, set: { if !$0 { backup.exported = nil } }),
            document: backup.exported, contentType: .json, defaultFilename: backup.fileName,
            onCompletion: backup.finishExport
        )
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.json]) { result in
            Task { await backup.open(result) }
        }
        .sheet(item: $backup.preview) { preview in
            ImportPreviewView(preview: preview) {
                backup.confirmImport()
                load()
            }
        }
        .alert(
            "Не получилось",
            isPresented: Binding(
                get: { backup.error != nil }, set: { if !$0 { backup.error = nil } })
        ) {
            Button("Понятно") {}
        } message: {
            Text(backup.error ?? "")
        }
    }

    private var backupSection: some View {
        Section {
            Button("Экспорт в файл", action: backup.makeFile)
            Button("Импорт из файла") { isImporting = true }
            ShareLink(item: backup.table, preview: SharePreview(backup.table.name)) {
                Text("Таблица для Excel (CSV)")
            }
            if let message = backup.message {
                Label(message, systemImage: "checkmark.circle.fill")
            }
        } header: {
            Text("Копия дневника")
        } footer: {
            if let reminder = backup.reminder {
                Text(
                    reminder.isNeeded
                        ? "\(reminder.text). Сохрани копию: дневник есть только на этом телефоне."
                        : reminder.text)
            }
        }
    }

    private var aboutSection: some View {
        Section {
            if let url = URL(string: "https://world.openfoodfacts.org") {
                Link("Open Food Facts", destination: url)
            }
        } header: {
            Text("О приложении")
        } footer: {
            Text(
                "Данные о товарах: Open Food Facts, лицензия ODbL.\n\(store.versionText)")
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            Text(value).font(.subheadline).foregroundStyle(Theme.inkSoft)
        }
    }

    private func load() {
        store.load()
        backup.load()
    }
}

#if DEBUG
    #Preview {
        if let dependencies = try? Demo.day.dependencies() { SettingsView(dependencies) }
    }
#endif
