import Foundation
import Synchronization

enum Reply: Sendable {
    case json(String)
    case data(Data)
    case status(Int)
    case failure(URLError.Code)

    static func jellyfin(_ version: String) -> Reply {
        .json(#"{"ServerName":"Den","Version":"\#(version)","ProductName":"Jellyfin Server"}"#)
    }
}

/// Answers requests inside the test process, so nothing touches the network.
final class StubServer: URLProtocol {
    private static let replies = Mutex<[String: Reply]>([:])

    private static let bodies = Mutex<[String: Data]>([:])

    /// The last body sent to a path.
    static func body(for host: String, path: String) -> Data? {
        bodies.withLock { $0[host + path] }
    }

    static func set(_ reply: Reply, for host: String, path: String) {
        replies.withLock { $0[host + path] = reply }
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    /// URLSession hands bodies to protocols as streams.
    private static func read(_ request: URLRequest) -> Data? {
        if let body = request.httpBody { return body }
        guard let stream = request.httpBodyStream else { return nil }
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while case let count = stream.read(&buffer, maxLength: buffer.count), count > 0 {
            data.append(buffer, count: count)
        }
        return data
    }

    override func startLoading() {
        guard let url = request.url, let client else { return }
        if let body = Self.read(request) { Self.bodies.withLock { $0[(url.host() ?? "") + url.path()] = body } }
        let reply = Self.replies.withLock { $0[(url.host() ?? "") + url.path()] } ?? .status(404)
        let status: Int, body: Data
        switch reply {
        case .json(let text): (status, body) = (200, Data(text.utf8))
        case .data(let data): (status, body) = (200, data)
        case .status(let code): (status, body) = (code, Data())
        case .failure(let code):
            client.urlProtocol(self, didFailWithError: URLError(code))
            return
        }
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!
        client.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client.urlProtocol(self, didLoad: body)
        client.urlProtocolDidFinishLoading(self)
    }
}

extension URLSessionConfiguration {
    static var stubbed: URLSessionConfiguration {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubServer.self]
        return configuration
    }
}
