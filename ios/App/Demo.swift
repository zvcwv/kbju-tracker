#if DEBUG
    import Foundation
    import KBJUCore

    /// Поддельная сборка для превью, UI-тестов и скриншотов: база в памяти, сети нет, часы стоят.
    /// Запуск: аргумент `--demo=day`. В сборке Release этого кода нет.
    enum Demo: String {
        /// Обычный день, цель ещё не закрыта.
        case day
        /// Цель закрыта с перебором.
        case full
        case empty
        /// Дневной лимит распознавания кончился.
        case limit
        /// Ключ ещё не вписан.
        case nokey
        /// На этикетке не видно, на что указаны цифры.
        case label
        /// База не открылась.
        case broken

        init?(arguments: [String]) {
            let prefix = "--demo="
            guard let argument = arguments.first(where: { $0.hasPrefix(prefix) }) else {
                return nil
            }
            self.init(rawValue: String(argument.dropFirst(prefix.count)))
        }

        private static let now = Date(timeIntervalSince1970: 1_798_713_000)  // 31.12.2026, 19:30
        private static let timeZone = TimeZone(identifier: "Asia/Seoul") ?? .gmt

        @MainActor
        func dependencies() throws -> Dependencies {
            if self == .broken { throw BrokenRowError(details: "пример для проверки экрана") }

            let store = LocalDiaryStore(
                container: try DiaryDatabase.inMemory(), now: { Self.now },
                timeZone: { Self.timeZone })
            // Как после настоящего «Записать»: блюда попадают и в «Недавнее».
            try store.confirm(drafts.map { ConfirmedFood(suggestion: nil, draft: $0) })

            // Своё имя у каждого запуска: настройки не переходят из теста в тест.
            let defaults = UserDefaults(suiteName: "demo-\(UUID().uuidString)") ?? .standard
            return Dependencies(
                diary: store, history: store, journal: store,
                resolver: FoodResolver(memory: store, catalog: FakeCatalog()),
                secrets: InMemorySecretStore(), settings: AppSettings(defaults),
                vision: { FakeVision(label: label, error: visionError) },
                checkKey: { key, _ async throws(VisionError) in
                    if key.contains("bad") { throw .badKey }
                },
                info: AppInfo(infoDictionary: Bundle.main.infoDictionary ?? [:]),
                now: { Self.now }, timeZone: { Self.timeZone })
        }

        private var visionError: VisionError? {
            switch self {
            case .limit: .dailyLimit(resetsAt: GeminiQuota.nextReset(after: Self.now))
            case .nokey: .noKey
            case .day, .full, .empty, .label, .broken: nil
            }
        }

        /// 505 ккал на порцию 120 г, но что это порция, модель не поняла.
        private var label: LabelResult {
            guard self == .label else { return .sample }
            return LabelResult(
                readable: true, productName: "Лапша", basis: .unclear, unit: .g,
                basisAmount: nil, packageAmount: 120, kcal: 505, proteinG: 10, carbsG: 74,
                fatG: 17)
        }

        private var drafts: [EntryDraft] {
            switch self {
            case .empty, .nokey, .label, .broken: []
            case .day, .limit: Self.meals
            case .full:
                Self.meals + [
                    Self.food(
                        "Говядина с рисом", nil, 550, (190, 13, 18, 7), .aiEstimate, .dinner, 19)
                ]
            }
        }

        private static let meals = [
            food("Овсянка с бананом", nil, 320, (112, 4, 20, 2), .manual, .breakfast, 8),
            food("Молоко", "우유", 250, (64, 3, 5, 4), .openFoodFacts, .breakfast, 8, unit: .ml),
            food("Куриная грудка", "닭가슴살", 200, (165, 31, 0, 4), .label, .lunch, 13),
            food("Рис", "밥", 210, (130, 3, 28, 0), .aiEstimate, .lunch, 13),
            food("Шин рамён", "신라면", 120, (421, 8, 62, 14), .openFoodFacts, .snack, 17),
        ]

        private static func food(
            _ name: String, _ nameKo: String?, _ grams: Decimal,
            _ per100: (Decimal, Decimal, Decimal, Decimal), _ source: FoodSource, _ meal: Meal,
            _ hour: Int, unit: AmountUnit = .g
        ) -> EntryDraft {
            EntryDraft(
                id: UUID(), name: name, nameKo: nameKo, grams: grams, unit: unit,
                per100: Per100(
                    kcal: per100.0, proteinG: per100.1, carbsG: per100.2, fatG: per100.3),
                source: source, origin: .manual, meal: meal,
                eatenAt: now.addingTimeInterval(Double(hour) * 3600 - 19.5 * 3600))
        }
    }
#endif
