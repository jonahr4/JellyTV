import Foundation
import Testing
import UIKit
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

    @Test func artworkUsesTheServersTags() async throws {
        StubServer.set(.json("""
        {"Items":[{"Id":"1","ImageTags":{"Primary":"p","Thumb":"t"},"BackdropImageTags":["b","c"]},
        {"Id":"2","BackdropImageTags":["b"]},{"Id":"3","ImageTags":{},"BackdropImageTags":[]}]}
        """), for: host, path: "/Items")
        let movies = try await service.movies()
        #expect(movies[0].poster?.url.absoluteString == "http://\(host)/Items/1/Images/Primary?tag=p")
        #expect(movies[0].wideImage?.url.absoluteString == "http://\(host)/Items/1/Images/Thumb?tag=t")
        #expect(movies[0].backdrop?.url.absoluteString == "http://\(host)/Items/1/Images/Backdrop?tag=b")
        #expect(movies[1].poster == nil)
        #expect(movies[1].wideImage == movies[1].backdrop)
        #expect(movies[2].poster == nil && movies[2].wideImage == nil && movies[2].backdrop == nil)
        // The token must never end up in a cached address.
        #expect(movies[0].poster?.url.absoluteString.contains("token") == false)
        #expect(movies[0].poster?.filling(width: 500, height: 750).query() == "tag=p&fillWidth=500&fillHeight=750&quality=90")
    }

    @Test @MainActor func imagesAreDownloadedOnce() async throws {
        let url = try #require(URL(string: "http://\(host)/picture"))
        let store = ImageStore(configuration: .stubbed)
        #expect(await store.image(url) == nil)
        let picture = UIGraphicsImageRenderer(size: CGSize(width: 4, height: 6)).pngData { $0.fill(CGRect(x: 0, y: 0, width: 4, height: 6)) }
        StubServer.set(.data(picture), for: host, path: "/picture")
        let first = try #require(await store.image(url))
        StubServer.set(.status(404), for: host, path: "/picture")
        #expect(store.cached(url) === first)
        #expect(await store.image(url) === first)
    }

    @Test(arguments: [
        ("SDR", nil), ("HDR10", MovieVersion.DynamicRange.hdr), ("HDR10Plus", .hdr), ("DOVIWithHDR10", .dolbyVision),
        // Apple TV plays these as HDR10.
        ("DOVIWithEL", .hdr),
    ])
    func detailsFillTheMoviePage(range: String, expected: MovieVersion.DynamicRange?) async throws {
        StubServer.set(.json("""
        {"Id":"1","Name":"Night Ferry","OfficialRating":"R","Genres":["Drama"],"ImageTags":{"Logo":"l"},
        "MediaSources":[{"Id":"1","UseMostCompatibleTranscodingProfile":false,
        "MediaStreams":[{"Type":"Video","Index":0,"VideoRangeType":"\(range)"}]}]}
        """), for: host, path: "/Items/1")
        let details = try await service.details("1")
        #expect(details.item.title == "Night Ferry")
        #expect(details.item.logo?.fitting(width: 9, height: 3).query() == "tag=l&maxWidth=9&maxHeight=3&quality=90")
        #expect(details.rating == "R")
        #expect(details.genres == ["Drama"])
        #expect(details.versions.map(\.dynamicRange) == [expected])
    }

    @Test func versionsHaveNamesAndTracks() async throws {
        func file(_ id: String, _ width: Int, _ height: Int, _ range: String) -> String {
            """
            {"Id":"\(id)","Name":"File \(id)","DefaultAudioStreamIndex":1,"UseMostCompatibleTranscodingProfile":false,
            "MediaStreams":[{"Type":"Video","Index":0,"Width":\(width),"Height":\(height),"VideoRangeType":"\(range)"},
            {"Type":"Audio","Index":1,"Codec":"eac3","Profile":"Dolby Digital Plus + Dolby Atmos","Channels":6,"Language":"eng"},
            {"Type":"Audio","Index":2,"Codec":"aac","Channels":2,"Language":"eng","Title":"Director's Commentary"},
            {"Type":"Subtitle","Index":3,"Title":"Some.Release.Name","Language":"eng","IsTextSubtitleStream":true},
            {"Type":"Subtitle","Index":5,"Language":"fre","IsTextSubtitleStream":true},
            {"Type":"Subtitle","Index":6,"Language":"fre","IsTextSubtitleStream":true},
            {"Type":"Subtitle","Index":4,"DisplayTitle":"Pictures","IsTextSubtitleStream":false}]}
            """
        }
        let files = [file("a", 3840, 1600, "DOVIWithHDR10"), file("b", 1920, 800, "SDR"), file("c", 1920, 1080, "SDR")]
        StubServer.set(.json(#"{"Id":"1","MediaSources":[\#(files.joined(separator: ","))]}"#), for: host, path: "/Items/1")
        let versions = try await service.details("1").versions
        // The last two look alike, so they use their file names.
        #expect(versions.map(\.name) == ["4K Dolby Vision", "File b", "File c"])
        #expect(versions[0].audioTracks.map(\.name) == ["English, Dolby Atmos 5.1", "English, AAC Stereo, Commentary"])
        #expect(versions[0].defaultAudioID == 1)
        #expect(versions[0].resolution == "4K")
        #expect(versions[0].width == 3840)
        #expect(versions[0].subtitles.map(\.name) == ["English", "French (1)", "French (2)"])
    }

    @Test func castListsActorsOnce() async throws {
        StubServer.set(.json("""
        {"Id":"1","People":[{"Id":"d","Name":"Director","Type":"Director"},
        {"Id":"a","Name":"Ada","Role":"Mara","Type":"Actor","PrimaryImageTag":"t"},
        {"Id":"a","Name":"Ada","Role":"Her Twin","Type":"Actor"},{"Id":"b","Name":"Ben","Role":"","Type":"Actor"}]}
        """), for: host, path: "/Items/1")
        let cast = try await service.details("1").cast
        #expect(cast.map(\.name) == ["Ada", "Ben"])
        #expect(cast.map(\.role) == ["Mara", nil])
        #expect(cast[0].photo?.url.absoluteString == "http://\(host)/Items/a/Images/Primary?tag=t")
        #expect(cast[1].photo == nil)
    }

    @Test func relatedShowsOnlyMovies() async throws {
        StubServer.set(.json("""
        {"Items":[{"Id":"2","Name":"Glass River","Type":"Movie"},{"Id":"3","Name":"A Show","Type":"Series"}]}
        """), for: host, path: "/Items/1/Similar")
        #expect(try await service.related(to: MediaItem(id: "1", title: "", year: nil, runtimeMinutes: nil, overview: "")).map(\.title) == ["Glass River"])
    }

    @Test func homeRowsUseRecommendationsAndGenres() async throws {
        let six = (1...6).map { #"{"Id":"r\#($0)","Name":"R\#($0)"}"# }.joined(separator: ",")
        let library = (1...6).map { #"{"Id":"g\#($0)","Name":"G\#($0)","Genres":["Drama"]}"# }.joined(separator: ",")
        StubServer.set(
            .json(#"[{"BaselineItemName":"Night Ferry","RecommendationType":"SimilarToRecentlyPlayed","Items":[\#(six)]}]"#),
            for: host, path: "/Movies/Recommendations"
        )
        StubServer.set(.json(#"{"Items":[\#(library)]}"#), for: host, path: "/Items")
        #expect(try await service.homeRows().map(\.title) == ["Because You Watched Night Ferry", "Drama"])
        // Genres carry on without recommendations.
        StubServer.set(.status(500), for: host, path: "/Movies/Recommendations")
        #expect(try await service.homeRows().map(\.title) == ["Drama"])
    }
}
