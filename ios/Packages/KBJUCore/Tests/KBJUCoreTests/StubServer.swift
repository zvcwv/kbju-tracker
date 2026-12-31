import Foundation

/// Подменяет сеть: `URLSession` отдаёт заготовленные ответы и запоминает запросы.
/// Настоящих запросов из тестов нет.
final class StubServer: @unchecked Sendable {
    enum Reply {
        case http(Int, Data)
        case redirect(to: String)
        case failure(URLError.Code)
    }

    struct Request {
        let method: String
        let url: URL
        let headers: [String: String]
        let body: Data
    }

    let session: URLSession
    private let lock = NSLock()
    private let id = UUID().uuidString
    private var replies: [Reply]
    private var received: [Request] = []

    init(_ replies: Reply...) {
        self.replies = replies
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubProtocol.self]
        // Тесты идут параллельно, по заголовку запрос находит свой сервер.
        configuration.httpAdditionalHeaders = [StubProtocol.header: id]
        session = URLSession(configuration: configuration)
        StubProtocol.register(self, id: id)
    }

    var requests: [Request] { lock.withLock { received } }

    fileprivate func answer(_ request: Request) -> Reply {
        lock.withLock {
            received.append(request)
            return replies.isEmpty ? .failure(.badServerResponse) : replies.removeFirst()
        }
    }
}

final class StubProtocol: URLProtocol {
    static let header = "X-Stub-Server"
    private static let lock = NSLock()
    nonisolated(unsafe) private static var servers: [String: StubServer] = [:]

    static func register(_ server: StubServer, id: String) {
        lock.withLock { servers[id] = server }
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        guard let url = request.url, let id = request.value(forHTTPHeaderField: Self.header),
            let server = Self.lock.withLock({ Self.servers[id] })
        else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        let received = StubServer.Request(
            method: request.httpMethod ?? "", url: url,
            headers: request.allHTTPHeaderFields ?? [:], body: Self.body(of: request))

        switch server.answer(received) {
        case .http(let status, let data):
            if let response = HTTPURLResponse(
                url: url, statusCode: status, httpVersion: nil, headerFields: nil)
            {
                client?.urlProtocol(
                    self, didReceive: response, cacheStoragePolicy: .notAllowed)
            }
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        case .redirect(let target):
            if let response = HTTPURLResponse(
                url: url, statusCode: 302, httpVersion: nil, headerFields: ["Location": target]),
                let targetURL = URL(string: target)
            {
                var next = request
                next.url = targetURL
                client?.urlProtocol(self, wasRedirectedTo: next, redirectResponse: response)
                client?.urlProtocol(
                    self, didReceive: response, cacheStoragePolicy: .notAllowed)
            }
            client?.urlProtocolDidFinishLoading(self)
        case .failure(let code):
            client?.urlProtocol(self, didFailWithError: URLError(code))
        }
    }

    /// Внутри `URLProtocol` тело запроса приходит потоком.
    private static func body(of request: URLRequest) -> Data {
        if let body = request.httpBody { return body }
        guard let stream = request.httpBodyStream else { return Data() }
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while true {
            let count = stream.read(&buffer, maxLength: buffer.count)
            if count <= 0 { return data }
            data.append(buffer, count: count)
        }
    }
}

func fixture(_ path: String) -> Data {
    guard
        let url = Bundle.module.url(forResource: "Fixtures/\(path)", withExtension: nil),
        let data = try? Data(contentsOf: url)
    else { fatalError("Нет файла \(path)") }
    return data
}
