import AVFoundation
import Foundation
import Synchronization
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
        let source = try await service.playback(for: "movie", choices: PlaybackChoices())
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
        let source = try await service.playback(for: "movie", choices: PlaybackChoices())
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
        await #expect(throws: JellyfinError.cannotPlay) { try await service.playback(for: "movie", choices: PlaybackChoices()) }
    }

    @Test func profileListsOnlyWhatAppleTVPlays() throws {
        let profile = AppleTVProfile.device()
        let direct = try #require(profile.directPlayProfiles?.first)
        #expect(direct.container == "mp4,m4v,mov")
        #expect(direct.videoCodec == "hevc,h264")
        #expect(direct.audioCodec?.contains("eac3") == true)
        #expect(direct.audioCodec?.contains("dts") == false)
        #expect(!AppleTVProfile.videoRanges.contains("DOVIWithEL"))
    }

    @Test func hlsKeepsVideoAndConvertsOnlyWhatItMust() throws {
        let hls = try #require(AppleTVProfile.device().transcodingProfiles?.first)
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
        defer { task.cancel() }
        // The time isn't a number until a movie is loaded.
        for _ in 0..<200 where !(model.player.currentTime().seconds >= 0.5) {
            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(model.state == .playing)
        #expect(model.player.currentTime().seconds >= 0.5)
        await model.stop()
    }

    @Test func stopReportCarriesThePosition() async throws {
        StubServer.set(.json(""), for: host, path: "/Sessions/Playing/Stopped")
        let source = PlaybackSource(
            itemID: "movie", sourceID: "m1", sessionID: "s1", url: URL(string: "http://\(host)")!, method: .repackaged
        )
        try await service.report(PlaybackReport(event: .stopped, seconds: 12.5, isPaused: false), for: source)
        let body = try #require(StubServer.body(for: host, path: "/Sessions/Playing/Stopped"))
        let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(json["PositionTicks"] as? Int == 125_000_000)
        #expect(json["PlaySessionId"] as? String == "s1")
    }

    @Test @MainActor func resumesAndReportsInOrder() async throws {
        let service = RecordingService()
        let model = PlayerModel(
            item: FakeJellyfinService.library[3], startingAt: 20, service: service, reportInterval: .milliseconds(200)
        )
        let task = Task { await model.run() }
        for _ in 0..<200 where !(model.player.currentTime().seconds >= 21) {
            try await Task.sleep(for: .milliseconds(100))
        }
        task.cancel()
        await model.stop()
        let reports = service.reports.withLock { $0 }
        #expect(reports.first?.event == .started)
        #expect(reports.last?.event == .stopped)
        #expect(reports.count(where: { $0.event == .progress }) >= 2)
        // Nothing may report a position before the resume point, or it would be lost.
        #expect(reports.allSatisfy { $0.seconds >= 19.9 })
        #expect((reports.last?.seconds ?? 0) >= 21)
    }

    @Test @MainActor func finishingReportsTheEnd() async throws {
        let service = RecordingService()
        let end = Double(FakeMovie.seconds)
        let model = PlayerModel(item: FakeJellyfinService.library[3], startingAt: end - 2, service: service)
        await model.run()
        #expect(model.state == .finished)
        await model.stop()
        #expect((service.reports.withLock { $0.last?.seconds } ?? 0) > end - 1)
    }

    @Test @MainActor func failedReportsDoNotStopTheMovie() async throws {
        let service = RecordingService(fails: true)
        let model = PlayerModel(item: FakeJellyfinService.library[3], service: service, reportInterval: .milliseconds(100))
        let task = Task { await model.run() }
        for _ in 0..<200 where !(model.player.currentTime().seconds >= 1) {
            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(model.state == .playing)
        task.cancel()
        await model.stop()
    }

    @Test func listsAudioTracksForPreparedStreams() async throws {
        answer("""
        {"PlaySessionId":"s1","MediaSources":[{"Id":"m1","SupportsDirectPlay":false,"DefaultAudioStreamIndex":2,
        "TranscodingUrl":"/videos/movie/master.m3u8?TranscodeReasons=ContainerNotSupported",
        "UseMostCompatibleTranscodingProfile":false,"MediaStreams":[
        {"Type":"Video","Index":0},{"Type":"Audio","Index":1,"Language":"eng","Codec":"dts","Profile":"DTS-HD MA","Channels":6,"Title":"Made by someone"},
        {"Type":"Audio","Index":2,"Language":"fre"},{"Type":"Subtitle","Index":3,"IsTextSubtitleStream":true}]}]}
        """)
        let source = try await service.playback(for: "movie", choices: PlaybackChoices())
        #expect(source.audioTracks == [
            AudioTrack(id: 1, name: "English, DTS-HD 5.1", language: "eng"), AudioTrack(id: 2, name: "French", language: "fre"),
        ])
        #expect(source.audioTrackID == 2)
    }

    @Test func choosingATrackAsksForIt() async throws {
        answer("""
        {"MediaSources":[{"Id":"m1","SupportsDirectPlay":false,"TranscodingUrl":"/videos/movie/master.m3u8",
        "UseMostCompatibleTranscodingProfile":false}]}
        """)
        _ = try await service.playback(for: "movie", choices: PlaybackChoices(audioTrackID: 2))
        let body = try #require(StubServer.body(for: host, path: "/Items/movie/PlaybackInfo"))
        let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(json["AudioStreamIndex"] as? Int == 2)
        // Jellyfin ignores both choices without this.
        #expect(json["MediaSourceId"] as? String == "movie")
        #expect(json["SubtitleStreamIndex"] as? Int == -1)
        #expect(json["EnableDirectPlay"] as? Bool == false)
    }

    @Test func choosingAVersionAsksForThatFile() async throws {
        answer("""
        {"MediaSources":[{"Id":"other","Container":"mp4","SupportsDirectPlay":true,"UseMostCompatibleTranscodingProfile":false}]}
        """)
        let source = try await service.playback(for: "movie", choices: PlaybackChoices(versionID: "other"))
        let body = try #require(StubServer.body(for: host, path: "/Items/movie/PlaybackInfo"))
        let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(json["MediaSourceId"] as? String == "other")
        #expect(source.sourceID == "other")
        #expect(source.url.query()?.contains("mediaSourceId=other") == true)
    }

    @Test func lowerQualityIsAskedFor() async throws {
        answer("""
        {"MediaSources":[{"Id":"m1","SupportsDirectPlay":false,"Bitrate":12000000,"TranscodingUrl":"/videos/movie/master.m3u8",
        "UseMostCompatibleTranscodingProfile":false,"MediaStreams":[{"Type":"Video","Index":0,"Width":1920,"Height":800,"VideoRangeType":"SDR"}]}]}
        """)
        let source = try await service.playback(for: "movie", choices: PlaybackChoices(maxBitrate: 5_000_000))
        #expect(source.lowerQualities.map(\.bitrate) == [10_000_000, 5_000_000, 2_500_000])
        #expect(source.originalQuality == "1080p, 12 Mbps")
        let body = try #require(StubServer.body(for: host, path: "/Items/movie/PlaybackInfo"))
        let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(json["MaxStreamingBitrate"] as? Int == 5_000_000)
        let profile = try #require(json["DeviceProfile"] as? [String: Any])
        #expect(profile["MaxStreamingBitrate"] as? Int == 5_000_000)
        let limits = (profile["CodecProfiles"] as? [[String: Any]] ?? []).flatMap { $0["Conditions"] as? [[String: Any]] ?? [] }
        #expect(limits.filter { $0["Property"] as? String == "Width" }.map { $0["Value"] as? String } == ["1280", "1280"])
    }

    @Test func lowerQualitiesFitTheFile() {
        let movie = MovieVersion(id: "1", width: 3840, bitrate: 25_000_000)
        #expect(StreamingQuality.lower(than: movie).map(\.resolution) == ["1080p", "1080p", "720p", "480p"])
        // A 1080p file is never offered in 4K, however big it is.
        #expect(StreamingQuality.lower(than: MovieVersion(id: "1", width: 1920, bitrate: 60_000_000)).first?.resolution == "1080p")
        #expect(StreamingQuality.lower(than: MovieVersion(id: "1", width: 3840, bitrate: 60_000_000, dynamicRange: .hdr)).isEmpty)
        #expect(StreamingQuality.lower(than: MovieVersion(id: "1")).isEmpty)
        #expect(StreamingQuality.name(nil) == "Original")
        #expect(StreamingQuality.name(StreamingQuality.matching(2_500_000)) == "480p, 2.5 Mbps")
    }

    @Test @MainActor func changingQualityKeepsThePosition() async throws {
        let service = RecordingService()
        let model = PlayerModel(item: FakeJellyfinService.library[3], startingAt: 20, service: service)
        let task = Task { await model.run() }
        for _ in 0..<200 where !(model.player.currentTime().seconds >= 21) {
            try await Task.sleep(for: .milliseconds(100))
        }
        let first = model.player.currentItem
        model.chooseQuality(5_000_000)
        for _ in 0..<200 where model.player.currentItem === first || model.state != .playing {
            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(model.player.currentTime().seconds >= 20.9)
        #expect(service.requestedBitrates.withLock { $0 } == [nil, 5_000_000])
        task.cancel()
        await model.stop()
    }

    @Test @MainActor func failedQualityGoesBackToTheOriginal() async throws {
        let service = RecordingService(brokenBelowOriginal: true)
        let model = PlayerModel(item: FakeJellyfinService.library[3], startingAt: 20, service: service)
        let task = Task { await model.run() }
        for _ in 0..<200 where !(model.player.currentTime().seconds >= 21) {
            try await Task.sleep(for: .milliseconds(100))
        }
        model.chooseQuality(5_000_000)
        for _ in 0..<200 where service.requestedBitrates.withLock({ $0.count }) < 3 || model.state != .playing {
            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(service.requestedBitrates.withLock { $0 } == [nil, 5_000_000, nil])
        #expect(model.maxBitrate == nil)
        #expect(model.player.currentTime().seconds >= 20.9)
        task.cancel()
        await model.stop()
    }

    @Test func preparedStreamsListTextSubtitles() async throws {
        answer("""
        {"MediaSources":[{"Id":"m1","SupportsDirectPlay":false,
        "TranscodingUrl":"/videos/movie/master.m3u8?SubtitleMethod=Encode&hevc-rangetype=SDR,HDR10&Tag=a%2Bb",
        "UseMostCompatibleTranscodingProfile":false}]}
        """)
        let source = try await service.playback(for: "movie", choices: PlaybackChoices())
        #expect(source.url.query() == "SubtitleMethod=Hls&hevc-rangetype=SDR,HDR10&Tag=a%2Bb")
    }

    @Test func simpleAudioAsksOnlyForAAC() async throws {
        answer("""
        {"MediaSources":[{"Id":"m1","SupportsDirectPlay":false,"TranscodingUrl":"/videos/movie/master.m3u8",
        "UseMostCompatibleTranscodingProfile":false}]}
        """)
        _ = try await service.playback(for: "movie", choices: PlaybackChoices(simpleAudio: true))
        let body = try #require(StubServer.body(for: host, path: "/Items/movie/PlaybackInfo"))
        let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        let profile = try #require(json["DeviceProfile"] as? [String: Any])
        let hls = try #require((profile["TranscodingProfiles"] as? [[String: Any]])?.first)
        #expect(hls["AudioCodec"] as? String == "aac")
        #expect(json["EnableDirectPlay"] as? Bool == false)
    }

    @Test @MainActor func brokenStreamIsRetriedWithSimpleAudio() async throws {
        let service = RecordingService(brokenUntilSimple: true)
        let model = PlayerModel(item: FakeJellyfinService.library[3], startingAt: 20, service: service)
        let task = Task { await model.run() }
        for _ in 0..<200 where !(model.player.currentTime().seconds >= 21) {
            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(model.state == .playing)
        #expect(model.player.currentTime().seconds >= 20.9)
        #expect(service.requestedSimple.withLock { $0 } == [false, true])
        task.cancel()
        await model.stop()
    }

    /// Subtitle files next to a movie only show up in a stream the server prepares.
    @Test func separateSubtitlesUseAPreparedStream() async throws {
        answer("""
        {"MediaSources":[{"Id":"m1","Container":"mp4","SupportsDirectPlay":true,
        "TranscodingUrl":"/videos/movie/master.m3u8","UseMostCompatibleTranscodingProfile":false,
        "MediaStreams":[{"Type":"Subtitle","Index":0,"IsExternal":true,"IsTextSubtitleStream":true}]}]}
        """)
        let source = try await service.playback(for: "movie", choices: PlaybackChoices())
        #expect(source.method == .repackaged)
        #expect(source.url.path() == "/videos/movie/master.m3u8")
    }

    @Test @MainActor func switchingAudioKeepsThePosition() async throws {
        let service = RecordingService()
        let model = PlayerModel(item: FakeJellyfinService.library[3], startingAt: 20, service: service)
        let task = Task { await model.run() }
        for _ in 0..<200 where !(model.player.currentTime().seconds >= 21) {
            try await Task.sleep(for: .milliseconds(100))
        }
        let first = model.player.currentItem
        model.chooseAudio(2)
        for _ in 0..<200 where model.player.currentItem === first || model.state != .playing {
            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(model.player.currentTime().seconds >= 20.9)
        #expect(service.requestedAudio.withLock { $0 } == [nil, 2])
        task.cancel()
        await model.stop()
    }

    @Test(arguments: [true, false]) @MainActor func endingAnEpisodeGoesOnToTheNext(goesOn: Bool) async throws {
        let service = RecordingService()
        let settings = AppSettings(store: UserDefaults(suiteName: "test-\(UUID().uuidString)")!)
        settings.playsNextEpisode = goesOn
        // The last of a season, so this also crosses into the next one.
        let first = try #require(FakeJellyfinService.allEpisodes(of: "Saltwater County").first { $0.title == "Undertow" })
        let model = PlayerModel(item: first, startingAt: Double(FakeMovie.seconds) - 3, service: service, settings: settings)
        let task = Task { await model.run() }
        for _ in 0..<300 where model.state != .finished && !(model.item.id != first.id && model.state == .playing) {
            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(model.item.title == (goesOn ? "Storm Season" : "Undertow"))
        #expect(service.requestedItems.withLock { $0.count } == (goesOn ? 2 : 1))
        if goesOn {
            // The first one ended at its end, and the next starts at its beginning.
            let reports = service.reports.withLock { $0 }
            let stop = try #require(reports.firstIndex { $0.event == .stopped })
            #expect(reports[stop].seconds > Double(FakeMovie.seconds) - 1)
            #expect((reports.dropFirst(stop + 1).first?.seconds ?? 99) < 1)
        } else {
            #expect(model.state == .finished)
        }
        task.cancel()
        await model.stop()
    }

    @Test @MainActor func nextEpisodeIsOfferedOnlyNearTheEnd() async throws {
        let service = RecordingService()
        let settings = AppSettings(store: UserDefaults(suiteName: "test-\(UUID().uuidString)")!)
        let first = try #require(FakeJellyfinService.allEpisodes(of: "Small Hours").first)
        let model = PlayerModel(item: first, startingAt: Double(FakeMovie.seconds) - PlayerModel.offerSeconds - 3, service: service, settings: settings)
        let task = Task { await model.run() }
        for _ in 0..<200 where model.state != .playing { try await Task.sleep(for: .milliseconds(50)) }
        #expect(model.offered == nil)
        for _ in 0..<200 where model.offered == nil { try await Task.sleep(for: .milliseconds(100)) }
        #expect(model.offered?.title == "The Night Bus")
        model.playNext()
        for _ in 0..<200 where model.item.id == first.id || model.state != .playing { try await Task.sleep(for: .milliseconds(100)) }
        #expect(model.item.title == "The Night Bus")
        #expect(model.offered == nil)
        task.cancel()
        await model.stop()
    }

    @Test @MainActor func brokenFileShowsAMessage() async throws {
        let model = PlayerModel(item: FakeJellyfinService.library[3], service: FakeJellyfinService(mode: .library))
        await model.run()
        #expect(model.state == .failed("Apple TV can't play this file's format."))
    }
}

/// Plays the fake movie and remembers every report.
private final class RecordingService: JellyfinService {
    let reports = Mutex<[PlaybackReport]>([])
    let requestedItems = Mutex<[String]>([])
    let requestedAudio = Mutex<[Int?]>([])
    let requestedSimple = Mutex<[Bool]>([])
    let requestedBitrates = Mutex<[Int?]>([])
    private let fails: Bool
    private let brokenUntilSimple: Bool
    private let brokenBelowOriginal: Bool

    init(fails: Bool = false, brokenUntilSimple: Bool = false, brokenBelowOriginal: Bool = false) {
        self.brokenBelowOriginal = brokenBelowOriginal
        self.fails = fails
        self.brokenUntilSimple = brokenUntilSimple
    }

    func playback(for itemID: String, choices: PlaybackChoices) async throws -> PlaybackSource {
        requestedItems.withLock { $0.append(itemID) }
        requestedAudio.withLock { $0.append(choices.audioTrackID) }
        requestedSimple.withLock { $0.append(choices.simpleAudio) }
        requestedBitrates.withLock { $0.append(choices.maxBitrate) }
        if (brokenUntilSimple && !choices.simpleAudio) || (brokenBelowOriginal && choices.maxBitrate != nil) {
            let missing = URL(filePath: "/missing.mp4")
            return PlaybackSource(itemID: itemID, sourceID: itemID, sessionID: "s", url: missing, method: .repackaged)
        }
        return PlaybackSource(itemID: itemID, sourceID: itemID, sessionID: "s", url: try await FakeMovie.url(), method: .directPlay)
    }

    func report(_ report: PlaybackReport, for source: PlaybackSource) async throws {
        reports.withLock { $0.append(report) }
        if fails { throw JellyfinError.offline }
    }

    func endJob(for source: PlaybackSource) async throws {}
    func details(_ id: String) async throws -> MovieDetails {
        try await FakeJellyfinService(mode: .library).details(id)
    }
    func related(to item: MediaItem) async throws -> [MediaItem] { [] }
    func titles(with person: CastMember) async throws -> [MediaItem] { [] }
    func shows() async throws -> [MediaItem] { [] }
    func show(_ id: String) async throws -> ShowDetails { throw JellyfinError.offline }
    func episodes(of showID: String, in season: Season) async throws -> [MediaItem] { [] }
    func episode(after item: MediaItem) async throws -> MediaItem? {
        try await FakeJellyfinService(mode: .library).episode(after: item)
    }
    func server() async throws -> ServerInfo { throw JellyfinError.offline }
    func startQuickConnect() async throws -> QuickConnectRequest { throw JellyfinError.offline }
    func finishQuickConnect(_ request: QuickConnectRequest) async throws -> Session? { nil }
    func signIn(username: String, password: String) async throws -> Session { throw JellyfinError.offline }
    func signOut() async throws {}
    func home() async throws -> HomeContent { throw JellyfinError.offline }
    func homeRows() async throws -> [HomeRow] { [] }
    func userName() async throws -> String { "" }
    func movies() async throws -> [MediaItem] { [] }
}
