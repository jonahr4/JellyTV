import AVFoundation
import Foundation
import Testing
@testable import JellyTV

struct PlaybackTests {
    private let host = "\(UUID().uuidString.lowercased()).test"
    private var service: RemoteJellyfinService {
        let url = URL(string: "http://\(host)")!
        let user = Session(server: url, userID: "user", accessToken: "token")
        return RemoteJellyfinService(url: url, deviceID: "test", user: user, session: .stubbed)
    }

    private func answer(_ json: String) {
        StubServer.set(.json(json), for: host, path: "/Items/movie/PlaybackInfo")
    }

    @Test func directPlayOpensTheFileItself() async throws {
        answer("""
        {"PlaySessionId":"s1","MediaSources":[{"Id":"m1","Container":"mov,mp4,m4a","SupportsDirectPlay":true,
        "UseMostCompatibleTranscodingProfile":false}]}
        """)
        let source = try await service.playback(for: "movie")
        #expect(source.method == .directPlay)
        #expect(source.sessionID == "s1")
        #expect(source.url.path() == "/Videos/movie/stream.mov")
        #expect(source.url.query()?.contains("static=true") == true)
        #expect(source.url.query()?.contains("ApiKey=token") == true)
    }

    @Test(arguments: [
        ("ContainerNotSupported", PlaybackSource.Method.repackaged),
        ("ContainerNotSupported,%20AudioCodecNotSupported", .repackaged),
        ("VideoCodecTagNotSupported", .repackaged),
        ("ContainerNotSupported,VideoCodecNotSupported", .transcoded),
        ("VideoRangeTypeNotSupported", .transcoded),
    ])
    func tellsRepackagingFromTranscoding(reasons: String, expected: PlaybackSource.Method) async throws {
        answer("""
        {"PlaySessionId":"s1","MediaSources":[{"Id":"m1","SupportsDirectPlay":false,
        "TranscodingUrl":"/videos/movie/master.m3u8?ApiKey=token&TranscodeReasons=\(reasons)",
        "UseMostCompatibleTranscodingProfile":false}]}
        """)
        let source = try await service.playback(for: "movie")
        #expect(source.method == expected)
        #expect(source.url.host() == host)
        #expect(source.url.path() == "/videos/movie/master.m3u8")
    }

    @Test(arguments: [
        #"{"ErrorCode":"NoCompatibleStream"}"#,
        #"{"MediaSources":[]}"#,
        #"{"MediaSources":[{"Id":"m1","SupportsDirectPlay":false,"UseMostCompatibleTranscodingProfile":false}]}"#,
    ])
    func unplayableFilesAreReported(json: String) async {
        answer(json)
        await #expect(throws: JellyfinError.cannotPlay) { try await service.playback(for: "movie") }
    }

    @Test func profileListsOnlyWhatAppleTVPlays() throws {
        let profile = AppleTVProfile.device
        let direct = try #require(profile.directPlayProfiles?.first)
        #expect(direct.container == "mp4,m4v,mov")
        #expect(direct.videoCodec == "hevc,h264")
        #expect(direct.audioCodec?.contains("eac3") == true)
        #expect(direct.audioCodec?.contains("dts") == false)
        #expect(!AppleTVProfile.videoRanges.contains("DOVIWithEL"))
    }

    @Test func hlsKeepsVideoAndConvertsOnlyWhatItMust() throws {
        let hls = try #require(AppleTVProfile.device.transcodingProfiles?.first)
        #expect(hls.protocol == .hls)
        #expect(hls.container == "mp4")
        #expect(hls.videoCodec == "hevc,h264")
        // DTS becomes the first codec here, which carries 5.1.
        #expect(hls.audioCodec?.hasPrefix("eac3") == true)
        #expect(hls.audioCodec?.contains("dts") == false)
    }

    @Test func endingAJobTellsTheServer() async throws {
        StubServer.set(.json(""), for: host, path: "/Videos/ActiveEncodings")
        let source = PlaybackSource(
            itemID: "movie", sourceID: "m1", sessionID: "s1", url: URL(string: "http://\(host)")!, method: .repackaged
        )
        try await service.endJob(for: source)
        StubServer.set(.status(503), for: host, path: "/Videos/ActiveEncodings")
        await #expect(throws: JellyfinError.offline) { try await service.endJob(for: source) }
    }

    @Test @MainActor func playsAMovie() async throws {
        let item = FakeJellyfinService.library[0]
        let model = PlayerModel(item: item, service: FakeJellyfinService(mode: .library))
        let task = Task { await model.run() }
        defer { task.cancel(); model.stop() }
        // The time isn't a number until a movie is loaded.
        for _ in 0..<200 where !(model.player.currentTime().seconds >= 0.5) {
            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(model.state == .playing)
        #expect(model.player.currentTime().seconds >= 0.5)
    }

    @Test @MainActor func brokenFileShowsAMessage() async throws {
        let model = PlayerModel(item: FakeJellyfinService.library[3], service: FakeJellyfinService(mode: .library))
        await model.run()
        #expect(model.state == .failed("Apple TV can't play this file's format."))
    }
}
