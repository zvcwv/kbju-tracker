import Foundation
import Network

/// Следит за связью. Первое значение приходит сразу, остальные при каждой перемене.
enum Connection {
    static func changes() -> AsyncStream<Bool> {
        AsyncStream { continuation in
            let monitor = NWPathMonitor()
            monitor.pathUpdateHandler = { continuation.yield($0.status == .satisfied) }
            continuation.onTermination = { _ in monitor.cancel() }
            monitor.start(queue: DispatchQueue(label: "connection"))
        }
    }
}
