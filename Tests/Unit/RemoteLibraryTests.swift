import Foundation
import Testing
@testable import JellyTV

struct RemoteLibraryTests {
    private let host = "\(UUID().uuidString.lowercased()).test"

    private var service: RemoteJellyfinService {
        let url = URL(string: "http://\(host)")!
        let user = Session(server: url, userID: "user", accessToken: "token")
        return RemoteJellyfinService(url: url, deviceID: "test", user: user, session: .stubbed)
    }

    @Test func homeFillsBothRows() async throws {
        StubServer.set(.json("""
        {"Items":[{"Id":"1","Name":"Night Ferry","ProductionYear":2019,"RunTimeTicks":60000000000,
        "Overview":"A crossing.","UserData":{"Key":"1","PlaybackPositionTicks":15000000000}}]}
        """), for: host, path: "/UserItems/Resume")
        StubServer.set(.json(#"[{"Id":"2","Name":"Harbor Lights"}]"#), for: host, path: "/Items/Latest")

        let home = try await service.home()
        #expect(home.continueWatching == [
            MediaItem(
                id: "1", title: "Night Ferry", year: 2019, runtimeMinutes: 100, overview: "A crossing.",
                progress: 0.25, resumeSeconds: 1500
            ),
        ])
        #expect(home.recentlyAdded.map(\.title) == ["Harbor Lights"])
    }

    @Test func moviesWithMissingDetailsStillShow() async throws {
        StubServer.set(.json("""
        {"Items":[{"Id":"1"},{"Id":"2","Name":"Glass River","RunTimeTicks":0,"UserData":{"Key":"2","PlaybackPositionTicks":5}}]}
        """), for: host, path: "/Items")
        let movies = try await service.movies()
        #expect(movies.map(\.title) == ["Untitled", "Glass River"])
        #expect(movies.allSatisfy { $0.year == nil && $0.runtimeMinutes == nil && $0.progress == nil })
        #expect(movies[0].detailText.isEmpty)
    }

    @Test func unreachableServerIsOffline() async {
        StubServer.set(.failure(.cannotConnectToHost), for: host, path: "/UserItems/Resume")
        StubServer.set(.failure(.cannotConnectToHost), for: host, path: "/Items/Latest")
        await #expect(throws: JellyfinError.offline) { try await service.home() }
    }
}
