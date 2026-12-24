import Foundation
import Synchronization

enum Reply: Sendable {
    case json(String)
    case status(Int)
    case failure(URLError.Code)

    static func jellyfin(_ version: String) -> Reply {
        .json(#"{"ServerName":"Den","Version":"\#(version)","ProductName":"Jellyfin Server"}"#)
    }
}

/// Answers requests inside the test process, so nothing touches the network.
final class StubServer: URLProtocol {
    private static let replies = Mutex<[String: Reply]>([:])

    static func set(_ reply: Reply, for host: String, path: String) {
        replies.withLock { $0[host + path] = reply }
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        guard let url = request.url, let client else { return }
        let reply = Self.replies.withLock { $0[(url.host() ?? "") + url.path()] } ?? .status(404)
        let status: Int, body: String
        switch reply {
        case .json(let text): (status, body) = (200, text)
        case .status(let code): (status, body) = (code, "")
        case .failure(let code):
            client.urlProtocol(self, didFailWithError: URLError(code))
            return
        }
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!
        client.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client.urlProtocol(self, didLoad: Data(body.utf8))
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
