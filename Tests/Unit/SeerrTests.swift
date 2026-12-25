import Foundation
import Synchronization
import Testing
@testable import JellyTV

struct SeerrTests {
    private let host = "\(UUID().uuidString.lowercased()).test"

    private func answer(_ path: String, _ reply: Reply) {
        StubServer.set(reply, for: host, path: "/api/v1/" + path)
    }

    private func service(approve: @escaping @Sendable (String) async throws -> Void = { _ in }) -> SeerrService {
        answer("settings/public", .json(#"{"initialized":true,"mediaServerType":2}"#))
        answer("auth/jellyfin/quickconnect/initiate", .json(#"{"code":"123456","secret":"s"}"#))
        answer("auth/jellyfin/quickconnect/authenticate", .json("{}"))
        return SeerrService(server: URL(string: "http://\(host)/")!, configuration: .stubbed, approve: approve)
    }

    @Test func connectingApprovesTheCode() async throws {
        let approved = Mutex<[String]>([])
        try await service { code in approved.withLock { $0.append(code) } }.connect()
        #expect(approved.withLock { $0 } == ["123456"])
        let body = try #require(StubServer.body(for: host, path: "/api/v1/auth/jellyfin/quickconnect/authenticate"))
        #expect(String(decoding: body, as: UTF8.self) == #"{"secret":"s"}"#)
    }

    @Test func problemsAreToldApart() async {
        let refused = service { _ in throw JellyfinError.notSignedIn }
        await #expect(throws: RequestError.notAllowed) { try await refused.connect() }

        let other = service()
        answer("settings/public", .json("<html>"))
        answer("status", .json("<html>"))
        await #expect(throws: RequestError.notSeerr) { try await other.connect() }

        answer("settings/public", .json(#"{"initialized":true,"mediaServerType":4}"#))
        await #expect(throws: RequestError.notSetUp) { try await other.connect() }

        answer("settings/public", .failure(.cannotConnectToHost))
        answer("status", .failure(.cannotConnectToHost))
        await #expect(throws: RequestError.offline) { try await other.connect() }
    }

    @Test func rowsShareOneSignInAndSkipWhatIsMissing() async throws {
        let approved = Mutex(0)
        let service = service { _ in approved.withLock { $0 += 1 } }
        let movies = #"{"results":[{"id":7,"mediaType":"movie","title":"Blue Hour","releaseDate":"2023-05-01","posterPath":"/p.jpg","mediaInfo":{"status":5,"jellyfinMediaId":"abc"}},{"id":8,"title":"Second Winter","releaseDate":""}]}"#
        answer("discover/movies", .json(movies))
        answer("discover/movies/genre/35", .json(movies))
        let rows = try await service.storeRows()
        #expect(rows.map(\.title) == ["Popular", "Comedy"])
        #expect(approved.withLock { $0 } == 1)
        let first = try #require(rows.first?.movies.first)
        #expect(first.year == 2023)
        #expect(first.status == .available)
        #expect(first.libraryID == "abc")
        // Pictures come through the server too.
        #expect(first.poster?.absoluteString == "http://\(host)/imageproxy/tmdb/t/p/w500/p.jpg")
        #expect(rows.first?.movies.last?.year == nil)
    }

    @Test func searchShowsOnlyMovies() async throws {
        let service = service()
        answer("search", .json(#"{"results":[{"id":1,"mediaType":"tv","name":"A Show"},{"id":2,"mediaType":"person","name":"Ada"},{"id":3,"mediaType":"movie","title":"Low Tide"}]}"#))
        #expect(try await service.search("low & tide?").map(\.title) == ["Low Tide"])
    }

    @Test func requestsAreSentWithTheChosenQuality() async throws {
        let service = service()
        answer("request", .json("{}"))
        try await service.request(42, profile: QualityProfile(id: 6, name: "Ultra-HD", serverID: 1))
        let body = try #require(StubServer.body(for: host, path: "/api/v1/request"))
        let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(json["mediaId"] as? Int == 42)
        #expect(json["mediaType"] as? String == "movie")
        #expect(json["profileId"] as? Int == 6)
        answer("request", .status(409))
        await #expect(throws: RequestError.alreadyRequested) { try await service.request(42, profile: nil) }
        answer("request", .status(403))
        await #expect(throws: RequestError.notAllowed) { try await service.request(42, profile: nil) }
    }

    @Test(arguments: [(32, 0), (8192, 2), (2, 2)])
    func qualityIsOfferedOnlyToThoseAllowed(permissions: Int, count: Int) async throws {
        let service = service()
        answer("movie/7", .json(#"{"id":7,"title":"Blue Hour","runtime":0,"genres":[{"name":"Drama"}],"credits":{"cast":[{"name":"Ada"}]}}"#))
        answer("auth/me", .json(#"{"id":1,"permissions":\#(permissions)}"#))
        answer("service/radarr", .json(#"[{"id":0,"isDefault":true,"is4k":false}]"#))
        answer("service/radarr/0", .json(#"{"profiles":[{"id":4,"name":"HD"},{"id":5,"name":"Ultra-HD"}]}"#))
        let details = try await service.storeDetails(7)
        #expect(details.profiles.count == count)
        #expect(details.genres == ["Drama"])
        #expect(details.cast == ["Ada"])
        #expect(details.runtimeMinutes == nil)
    }
}
