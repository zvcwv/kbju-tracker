import KBJUCore
import SwiftUI

struct GeminiView: View {
    @State private var store: GeminiStore
    @State private var isDeleting = false

    init(_ dependencies: Dependencies) {
        _store = State(initialValue: GeminiStore(dependencies))
    }

    var body: some View {
        Form {
            Section("Что увидит Google") {
                Text(
                    """
                    На бесплатном тарифе Google использует запросы для улучшения своих продуктов, \
                    их могут читать люди.
                    """)
                Text(
                    """
                    Уходят только снимок или текст еды и названия частых блюд. Геометка со снимка \
                    удаляется. Вес, цели и дневник остаются на телефоне.
                    """)
            }
            keySection
            Section {
                Picker("Модель", selection: $store.model) {
                    ForEach(GeminiModel.allCases, id: \.self) { model in
                        Text(model == .standard ? "\(model.title), обычная" : model.title)
                            .tag(model)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            } header: {
                Text("Модель")
            }
            Section {
                LabeledContent("Запросов сегодня", value: "\(store.requestsToday)")
                if let url = URL(string: "https://aistudio.google.com/rate-limit") {
                    Link("Посмотреть свой лимит", destination: url)
                }
            } footer: {
                Text("\(store.resetText). Сколько запросов бесплатно, решает Google.")
            }
        }
        .themedForm()
        .navigationTitle("Распознавание")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: store.load)
    }

    @ViewBuilder private var keySection: some View {
        Section {
            if let key = store.savedKey {
                LabeledContent("Ключ Gemini", value: key)
                checkRow
                Button("Удалить ключ", role: .destructive) { isDeleting = true }
                    .confirmationDialog("Удалить ключ?", isPresented: $isDeleting) {
                        Button("Удалить", role: .destructive, action: store.deleteKey)
                    } message: {
                        Text("Фото и текст перестанут распознаваться. Дневник не изменится.")
                    }
            } else {
                SecureField("Ключ Gemini", text: $store.input)
                    .textContentType(nil)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    // Иначе на русской раскладке латинские буквы не ввести.
                    .keyboardType(.asciiCapable)
                    .submitLabel(.done)
                    .onSubmit(save)
                Button("Сохранить и проверить", action: save)
                    .disabled(store.input.isEmpty)
                if let url = URL(string: "https://aistudio.google.com/apikey") {
                    Link("Получить бесплатный ключ", destination: url)
                }
            }
            if let error = store.error {
                Label(error, systemImage: "exclamationmark.circle")
            }
        } header: {
            Text("Ключ")
        } footer: {
            Text("Ключ лежит в защищённом хранилище iPhone. В экспорт дневника он не попадает.")
        }
    }

    @ViewBuilder private var checkRow: some View {
        switch store.check {
        case .none: EmptyView()
        case .running:
            HStack(spacing: 10) {
                ProgressView()
                Text("Проверяю…")
            }
        case .passed: Label("Ключ работает", systemImage: "checkmark.circle.fill")
        case .failed(let message): Label(message, systemImage: "exclamationmark.circle")
        }
        Button("Проверить") { Task { await store.checkKey() } }
            .disabled(store.check == .running)
    }

    private func save() {
        Task { await store.saveKey() }
    }
}

/// Настройки распознавания для других экранов: им незачем знать, какая модель внутри.
struct RecognitionSettingsView: View {
    let dependencies: Dependencies

    init(_ dependencies: Dependencies) {
        self.dependencies = dependencies
    }

    var body: some View {
        GeminiView(dependencies)
    }
}

#if DEBUG
    #Preview {
        if let dependencies = try? Demo.day.dependencies() {
            NavigationStack { GeminiView(dependencies) }
        }
    }
#endif
