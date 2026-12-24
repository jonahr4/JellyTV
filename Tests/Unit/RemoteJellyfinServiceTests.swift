import Foundation
import Testing
@testable import JellyTV

struct RemoteJellyfinServiceTests {
    @Test func reportsNameAndVersion() async throws {
        let info = try await service(.json(#"{"ServerName":"Den","Version":"12.1.0","ProductName":"Jellyfin Server"}"#)).server()
        #expect(info == ServerInfo(name: "Den", version: "12.1.0"))
    }

    @Test(arguments: ["12.1", "12.1.3", "12.10.0", "13.0.0"])
    func acceptsSupportedVersions(version: String) async throws {
        #expect(try await service(.jellyfin(version)).server().version == version)
    }

    @Test(arguments: ["9.9.9", "10.11.0", "12.0.9"])
    func rejectsOlderVersions(version: String) async {
        await #expect(throws: JellyfinError.unsupportedVersion(version)) {
            try await service(.jellyfin(version)).server()
        }
    }

    @Test(arguments: [
        Reply.json("<html>Router</html>"),
        .json("{}"),
        .json(#"{"ServerName":"Den","Version":"4.9.0"}"#),
        .status(404),
    ])
    func recognizesOtherServers(reply: Reply) async {
        await #expect(throws: JellyfinError.notJellyfin) { try await service(reply).server() }
    }

    @Test(arguments: [Reply.failure(.cannotConnectToHost), .failure(.timedOut), .failure(.cannotFindHost), .status(503)])
    func reportsUnreachableServer(reply: Reply) async {
        await #expect(throws: JellyfinError.offline) { try await service(reply).server() }
    }

    @Test func cancellingIsNotAFailure() async {
        await #expect(throws: CancellationError.self) { try await service(.failure(.cancelled)).server() }
    }

    @Test func keepsThePathInTheAddress() async throws {
        let url = URL(string: "http://\(UUID().uuidString.lowercased()).test/jellyfin")!
        StubServer.set(.jellyfin("12.1.0"), for: url.host()!, path: "/jellyfin/System/Info/Public")
        _ = try await RemoteJellyfinService(url: url, deviceID: "test", session: .stubbed).server()
    }

    @Test(arguments: [
        ("media.test:8096", "http://media.test:8096"),
        (" 192.0.2.1:8096 ", "http://192.0.2.1:8096"),
        ("https://media.test/jellyfin", "https://media.test/jellyfin"),
    ])
    func readsTypedAddress(text: String, expected: String) {
        #expect(ServerAddress.url(from: text)?.absoluteString == expected)
    }

    @Test(arguments: ["", "http://", "ftp://media.test", "two words", "http://name:secret@media.test"])
    func rejectsBadAddress(text: String) {
        #expect(ServerAddress.url(from: text) == nil)
    }

    /// Runs only when TEST_RUNNER_JELLYTV_SERVER is set, so CI never needs a server.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["JELLYTV_SERVER"] != nil))
    func realServerAnswers() async throws {
        let text = try #require(ProcessInfo.processInfo.environment["JELLYTV_SERVER"])
        let url = try #require(ServerAddress.url(from: text))
        let info = try await RemoteJellyfinService(url: url, deviceID: UUID().uuidString).server()
        #expect(!info.name.isEmpty)
    }

    /// Each test gets its own host name, so tests can run at the same time.
    private func service(_ reply: Reply) -> RemoteJellyfinService {
        let host = "\(UUID().uuidString.lowercased()).test"
        StubServer.set(reply, for: host, path: "/System/Info/Public")
        return RemoteJellyfinService(url: URL(string: "http://\(host)")!, deviceID: "test", session: .stubbed)
    }
}
