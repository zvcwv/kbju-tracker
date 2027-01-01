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
        /// 60 дней еды и веса.
        case month
        /// 200 записей за один день: проверить прокрутку.
        case many
        /// Дневной лимит распознавания кончился.
        case limit
        /// Ключ ещё не вписан.
        case nokey
        /// На этикетке не видно, на что указаны цифры.
        case label
        /// Связи нет.
        case offline
        /// В очереди три снимка: готов, ждёт и не распознался.
        case queue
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
            if self == .month {
                let today = DayKey(date: Self.now, timeZone: Self.timeZone)
                for (kg, daysAgo) in Self.weights {
                    try store.setWeight(kg, on: today.adding(days: -daysAgo))
                }
            }

            let vision: () -> any FoodVision = { FakeVision(label: label, error: visionError) }
            let queue = PhotoQueue(
                store: store,
                folder: PhotoFolder(.temporaryDirectory.appending(path: UUID().uuidString)),
                vision: vision, frequentFoods: { [] }, now: { Self.now },
                timeZone: { Self.timeZone })
            if self == .queue { try fill(queue) }

            // Своё имя у каждого запуска: настройки не переходят из теста в тест.
            let defaults = UserDefaults(suiteName: "demo-\(UUID().uuidString)") ?? .standard
            return Dependencies(
                diary: store, history: store, journal: store, queue: queue,
                connection: { AsyncStream { $0.yield(visionError != .offline) } },
                resolver: FoodResolver(memory: store, catalog: FakeCatalog()),
                secrets: InMemorySecretStore(), settings: AppSettings(defaults),
                vision: vision,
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
            case .offline, .queue: .offline
            case .day, .full, .empty, .month, .many, .label, .broken: nil
            }
        }

        @MainActor
        private func fill(_ queue: PhotoQueue) throws {
            let waiting: [(PendingPhoto.Kind, Decimal?, Double, PendingOutcome?)] = [
                (.photo, 300, 26, .photo(Analysis(id: UUID(), result: .sample))),
                (.label, nil, 2, nil),
                (
                    .photo, nil, 1,
                    .stopped(
                        VisionError.blocked.text(
                            now: Self.now, timeZone: Self.timeZone))
                ),
            ]
            for (kind, grams, hoursAgo, outcome) in waiting {
                let photo = PendingPhoto(
                    id: UUID(), kind: kind, scaleGrams: grams,
                    eatenAt: Self.now.addingTimeInterval(-hoursAgo * 3600))
                try queue.add(photo, ImagePreparation.prepare(.samplePlate))
                queue.keep(outcome, for: photo.id)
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
            case .day, .limit, .offline, .queue: Self.meals
            case .month: Self.twoMonths
            case .many: Self.manyEntries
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

        /// Ужин то больше, то меньше, каждый девятый день пропущен.
        private static let twoMonths: [EntryDraft] = (0..<60).filter { $0 % 9 != 5 }.flatMap(oneDay)

        /// По 50 записей на приём пищи, у каждой свой номер.
        private static let manyEntries: [EntryDraft] = (1...200).map { number in
            let meal = Meal.allCases[(number - 1) / 50]
            return food("Блюдо \(number)", nil, 10, (130, 3, 28, 0), .manual, meal, 8)
        }

        private static func oneDay(daysAgo: Int) -> [EntryDraft] {
            let dinner: Decimal = [600, 720, 680, 780, 640][daysAgo % 5]
            var drafts = [
                food("Овсянка с бананом", nil, 320, (112, 4, 20, 2), .manual, .breakfast, 8),
                food("Курица с рисом", nil, 550, (165, 18, 19, 2), .label, .lunch, 13),
                food("Говядина с рисом", nil, dinner, (190, 13, 18, 7), .aiEstimate, .dinner, 19),
            ]
            for index in drafts.indices {
                drafts[index].eatenAt -= Double(daysAgo) * 86_400
            }
            return drafts
        }

        /// Кг и сколько дней назад. За последнюю неделю рост меньше нормы.
        private static let weights: [(Decimal, Int)] = [
            (69, 58), (69.25, 53), (69.25, 48), (69.5, 44), (69.75, 39), (69.5, 35), (70, 30),
            (70.25, 25), (70.25, 20), (70.5, 16), (70.5, 12), (70.75, 10), (70.75, 8),
            (70.75, 5), (70.5, 3), (71, 0),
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
