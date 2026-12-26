import Foundation
import Testing
@testable import JellyTV

struct RemoteShowsTests {
    private let host = "\(UUID().uuidString.lowercased()).test"

    private var service: RemoteJellyfinService {
        let url = URL(string: "http://\(host)")!
        let user = Session(server: url, userID: "user", accessToken: "token")
        return RemoteJellyfinService(url: url, deviceID: "test", user: user, session: .stubbed)
    }

    private func episode(_ id: String, season: Int, number: Int, more: String = "") -> String {
        """
        {"Id":"\(id)","Name":"\(id)","Type":"Episode","SeriesId":"show","SeriesName":"The Cartographers","SeasonId":"s\(season)",
        "ParentIndexNumber":\(season),"IndexNumber":\(number)\(more)}
        """
    }

    private func set(_ path: String, _ items: String...) {
        StubServer.set(.json(#"{"Items":[\#(items.joined(separator: ","))]}"#), for: host, path: path)
    }

    @Test func episodesBorrowArtworkFromTheirShow() async throws {
        set("/Shows/show/Episodes", episode("one", season: 2, number: 5, more: """
        ,"IndexNumberEnd":6,"ImageTags":{"Primary":"still"},"SeriesPrimaryImageTag":"p","ParentBackdropItemId":"show",
        "ParentBackdropImageTags":["b"],"ParentLogoItemId":"show","ParentLogoImageTag":"l","RunTimeTicks":27000000000,
        "UserData":{"Key":"1","Played":true}
        """))
        let item = try #require(try await service.episodes(of: "show", in: Season(id: "s2", name: "Season 2")).first)
        #expect(item.wideImage?.url.absoluteString == "http://\(host)/Items/one/Images/Primary?tag=still")
        #expect(item.poster?.url.absoluteString == "http://\(host)/Items/show/Images/Primary?tag=p")
        #expect(item.backdrop?.url.absoluteString == "http://\(host)/Items/show/Images/Backdrop?tag=b")
        #expect(item.logo?.url.absoluteString == "http://\(host)/Items/show/Images/Logo?tag=l")
        #expect(item.isWatched)
        #expect(item.shelfTitle == "The Cartographers")
        #expect(item.shelfDetail == "S2, E5-6  ·  one")
        #expect(item.detailText == "Season 2, Episode 5-6  ·  45 min")
        #expect(item.show?.id == "show" && item.show?.kind == .show)
    }

    @Test func showPageHasSeasonsAndTheNextEpisode() async throws {
        StubServer.set(.json("""
        {"Id":"show","Name":"The Cartographers","Type":"Series","ProductionYear":2023,"RunTimeTicks":27000000000,"OfficialRating":"TV-14"}
        """), for: host, path: "/Items/show")
        set("/Shows/show/Seasons", #"{"Id":"s0","Name":"Specials","IndexNumber":0}"#, #"{"Id":"s1","Name":"Season 1","IndexNumber":1}"#)
        set("/Shows/NextUp", episode("two", season: 1, number: 2, more: """
        ,"MediaSources":[{"Id":"two","UseMostCompatibleTranscodingProfile":false}]
        """))
        set("/Shows/show/Episodes", episode("one", season: 1, number: 1))
        var show = try await service.show("show")
        #expect(show.item.kind == .show)
        #expect(show.item.detailText == "2023")
        #expect(show.seasons.map(\.name) == ["Season 1", "Specials"])
        #expect(show.next?.item.id == "two")
        #expect(show.next?.versions.map(\.id) == ["two"])
        // Nothing is next once everything is watched, so Play starts over.
        set("/Shows/NextUp")
        show = try await service.show("show")
        #expect(show.next?.item.id == "one")
        // The page still opens when that request fails.
        StubServer.set(.status(500), for: host, path: "/Shows/NextUp")
        #expect(try await service.show("show").seasons.count == 2)
    }

    @Test func nextEpisodeSkipsSpecialsAndMissingFiles() async throws {
        set(
            "/Shows/show/Episodes", episode("one", season: 1, number: 1), episode("extra", season: 0, number: 1),
            episode("unaired", season: 1, number: 2, more: #","LocationType":"Virtual""#), episode("two", season: 2, number: 1)
        )
        let all = try await service.episodes(of: "show", in: Season(id: "s1", name: ""))
        #expect(all.map(\.id) == ["one", "extra", "two"])
        #expect(try await service.episode(after: all[0])?.id == "two")
        #expect(try await service.episode(after: all[1]) == nil)
        #expect(try await service.episode(after: all[2]) == nil)
        #expect(try await service.episode(after: FakeJellyfinService.library[0]) == nil)
    }

    @Test func homeShowsEpisodesAndSurvivesWithoutThem() async throws {
        set("/UserItems/Resume", episode("one", season: 1, number: 1, more: #","RunTimeTicks":100,"UserData":{"Key":"1","PlaybackPositionTicks":50}"#))
        StubServer.set(.json("[]"), for: host, path: "/Items/Latest")
        set("/Shows/NextUp", episode("two", season: 1, number: 2))
        set("/Items", #"{"Id":"show","Name":"The Cartographers","Type":"Series"}"#)
        var home = try await service.home()
        #expect(home.continueWatching.map(\.id) == ["one"])
        #expect(home.nextUp.map(\.id) == ["two"])
        #expect(home.newShows.map(\.id) == ["show"])
        StubServer.set(.status(500), for: host, path: "/Shows/NextUp")
        StubServer.set(.status(500), for: host, path: "/Items")
        home = try await service.home()
        #expect(home.continueWatching.count == 1 && home.nextUp.isEmpty && home.newShows.isEmpty)
    }
}
