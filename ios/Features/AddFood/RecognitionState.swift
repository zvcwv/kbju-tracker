import Foundation
import KBJUCore

/// Что происходит с запросом к модели. Общее для фото, этикетки и текста.
enum RecognitionState: Equatable {
    case idle, running
    case failed(RecognitionFailure)
}

struct RecognitionFailure: Equatable {
    /// Чем помочь, кроме ручного ввода. Он есть всегда.
    enum Fix: Equatable {
        case settings, retry
        /// Связи нет: снимок может подождать её в очереди.
        case connection
    }

    let text: String
    let fix: Fix?

    init(text: String, fix: Fix?) {
        self.text = text
        self.fix = fix
    }

    init(_ error: VisionError, now: Date, timeZone: TimeZone) {
        text = error.text(now: now, timeZone: timeZone)
        fix =
            switch error.retry {
            case _ where error.isFixedInSettings: .settings
            case .never: nil
            case .whenOnline: .connection
            case .byButton: .retry
            }
    }
}

extension RecognitionState {
    /// Состояние после ошибки. Отмену показывать незачем: пользователь сам закрыл экран.
    @MainActor
    init(_ error: any Error, _ dependencies: Dependencies) {
        switch error {
        case VisionError.cancelled, is CancellationError:
            self = .idle
        case let error as VisionError:
            self = .failed(
                RecognitionFailure(
                    error, now: dependencies.now(), timeZone: dependencies.timeZone()))
        default:
            self = .failed(RecognitionFailure(text: error.localizedDescription, fix: .retry))
        }
    }
}
