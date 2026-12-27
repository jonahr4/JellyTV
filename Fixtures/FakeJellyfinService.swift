import Foundation
import Synchronization

/// Stands in for a server in the demo, tests, screenshots, and simulator runs.
struct FakeJellyfinService: JellyfinService {
    enum Mode: String {
        case library, empty, offline
        /// What "Try the Demo" opens. Everything in it plays.
        case demo
        /// Starts signed out. The code is approved after a few seconds.
        case signIn = "signin"
        /// Starts signed out. The code is never approved, which leaves time to use a password.
        case waiting = "signin-waiting"

        var startsSignedOut: Bool { self == .signIn || self == .waiting }
    }

    let mode: Mode
    /// Positions reported since launch, in seconds, so fake progress behaves like a server's.
    private static let positions = Mutex<[String: Double]>([:])

    /// Set `JELLYTV_FAKE` to library, empty, offline, signin, or signin-waiting.
    static func fromEnvironment(
        _ environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> FakeJellyfinService? {
        environment["JELLYTV_FAKE"].flatMap(Mode.init).map(FakeJellyfinService.init)
    }

    func server() async throws -> ServerInfo {
        if mode == .offline { throw JellyfinError.offline }
        return ServerInfo(name: mode == .demo ? "Demo" : "Living Room", version: "12.1.0")
    }

    func startQuickConnect() async throws -> QuickConnectRequest {
        if mode == .offline { throw JellyfinError.offline }
        return QuickConnectRequest(code: "482913", secret: String(Date.now.timeIntervalSinceReferenceDate))
    }

    func finishQuickConnect(_ request: QuickConnectRequest) async throws -> Session? {
        if mode == .waiting { return nil }
        guard let started = Double(request.secret) else { throw JellyfinError.codeExpired }
        guard Date.now.timeIntervalSinceReferenceDate - started > 5 else { return nil }
        return Self.session
    }

    /// Any password works except "wrong".
    func signIn(username: String, password: String) async throws -> Session {
        if mode == .offline { throw JellyfinError.offline }
        if password == "wrong" { throw JellyfinError.wrongPassword }
        return Self.session
    }

    func signOut() async throws {
        if mode == .offline { throw JellyfinError.offline }
    }

    private static let session = Session(
        server: URL(string: "http://media.test")!, userID: "fake", accessToken: "fake"
    )

    func home() async throws -> HomeContent {
        let movies = try await movies()
        let shows = try await shows()
        let next = shows.compactMap { Self.nextEpisode(of: $0.id) }
        return HomeContent(
            continueWatching: movies.filter { $0.progress != nil } + next.filter { $0.progress != nil },
            // Like Jellyfin, only shows someone has begun.
            nextUp: next.filter { item in
                item.progress == nil && Self.allEpisodes(of: item.episode?.showID).contains(where: \.isWatched)
            },
            recentlyAdded: movies.filter { $0.progress == nil },
            newShows: shows
        )
    }

    func userName() async throws -> String { "Sam" }

    func homeRows() async throws -> [HomeRow] {
        let movies = try await movies()
        guard !movies.isEmpty else { return [] }
        return [
            HomeRow(title: "Because You Watched Night Ferry", kind: .suggestion, items: Array(movies.suffix(6))),
            HomeRow(title: "Mystery", kind: .genre, items: Array(movies.dropFirst(2).prefix(6))),
        ]
    }

    func movies() async throws -> [MediaItem] {
        switch mode {
        case .library, .demo, .signIn, .waiting: Self.library.map(Self.updated)
        case .empty: []
        case .offline: throw JellyfinError.offline
        }
    }

    /// "Harbor Lights" can't be played, to show that message.
    func playback(for itemID: String, choices: PlaybackChoices) async throws -> PlaybackSource {
        if mode == .offline { throw JellyfinError.offline }
        if itemID == "Harbor Lights", mode != .demo { throw JellyfinError.cannotPlay }
        return PlaybackSource(
            itemID: itemID, sourceID: itemID, sessionID: "fake", url: try FakeMovie.url(), method: .directPlay,
            audioTracks: Self.audioTracks, audioTrackID: choices.audioTrackID ?? 1,
            originalQuality: "4K, 24.6 Mbps", lowerQualities: Array(StreamingQuality.all.suffix(3))
        )
    }

    func endJob(for source: PlaybackSource) async throws {}

    func details(_ id: String) async throws -> MovieDetails {
        let episodes = try await shows().flatMap { Self.allEpisodes(of: $0.id) }
        guard let item = try await (movies() + episodes).first(where: { $0.id == id }) else { throw JellyfinError.notJellyfin }
        return MovieDetails(
            item: item, rating: "PG-13", genres: ["Drama", "Mystery"],
            versions: Self.versions(id), cast: Self.cast
        )
    }

    func related(to item: MediaItem) async throws -> [MediaItem] {
        try await (item.kind == .show ? shows() : movies()).filter { $0.id != item.id }.suffix(8)
    }

    func titles(with person: CastMember) async throws -> [MediaItem] {
        try await Array(movies().prefix(3)) + shows().prefix(1)
    }

    static let cast = [("Ada Fenwick", "Mara"), ("Tomas Reyl", "The Surveyor"), ("Ines Okafor", nil), ("Leo Brandt", "Captain")]
        .map { CastMember(id: $0.0, name: $0.0, role: $0.1) }

    func report(_ report: PlaybackReport, for source: PlaybackSource) async throws {
        Self.positions.withLock { $0[source.itemID] = report.seconds }
    }

    /// Like Jellyfin, clears the position once a movie is nearly over.
    static func updated(_ item: MediaItem) -> MediaItem {
        guard let seconds = positions.withLock({ $0[item.id] }) else { return item }
        var item = item
        let fraction = seconds / Double(FakeMovie.seconds)
        item.progress = (0.01...0.9).contains(fraction) ? fraction : nil
        item.resumeSeconds = item.progress == nil ? nil : seconds
        if fraction > 0.9 { item.isWatched = true }
        return item
    }

    static func versions(_ id: String) -> [MovieVersion] {
        let subtitles = [SubtitleTrack(id: 3, name: "English", language: "eng"), SubtitleTrack(id: 4, name: "French", language: "fre")]
        return [
            MovieVersion(
                id: id, name: "4K HDR", resolution: "4K", width: 3840, height: 1600, videoCodec: "HEVC", container: "MKV",
                bitrate: 24_600_000, size: 23_600_000_000, dynamicRange: .hdr, audioTracks: audioTracks, defaultAudioID: 1,
                subtitles: subtitles
            ),
            MovieVersion(
                id: id + "-hd", name: "1080p", resolution: "1080p", width: 1920, height: 800, videoCodec: "H.264", container: "MP4",
                bitrate: 8_200_000, size: 7_900_000_000, audioTracks: [audioTracks[0]], defaultAudioID: 1, subtitles: subtitles
            ),
        ]
    }

    private static let audioTracks = [
        AudioTrack(id: 1, name: "English, AAC 5.1"),
        AudioTrack(id: 2, name: "French, AAC Stereo"),
    ]

    static let library: [MediaItem] = [
        item("The Salt Road", 2024, 128, "A retired surveyor walks an abandoned trade route to find the town missing from every map she drew.", 0.42),
        item("Night Ferry", 2019, 97, "Eleven strangers share the last crossing of the season. Only ten bought a ticket.", 0.71),
        item("Paper Lanterns", 2022, 113, "Two sisters reopen their father's workshop for one final festival.", 0.18),
        item("Harbor Lights", 1987, 104, "A lighthouse keeper starts receiving replies to signals he never sent."),
        item("Low Winter Sun", 2025, 141, "A small-town detective has until the thaw to solve a case nobody else believes is one."),
        item("The Long Orchard", 2016, 119, "Three generations fight over a single harvest."),
        item("Copper Sky", 2023, 132, "A pilot grounded by weather hears a distress call from a plane that landed years ago."),
        item("A Quiet Tuesday", 2020, 89, "Nothing happens in Millbrook until the clock on the town hall runs backward."),
        item("North of Here", 2021, 107, "A mail carrier takes the wrong road and decides to keep going."),
        item("The Understudy", 1996, 101, "She knows every line of the play, including the ones that were cut."),
        item("Glass River", 2026, 124, "An engineer returns to the valley her dam was built to flood."),
        item("Last Call at Maro's", 2018, 94, "A neighborhood bar closes for good, one story at a time."),
    ]

    private static func item(
        _ title: String, _ year: Int, _ runtime: Int, _ overview: String, _ progress: Double? = nil
    ) -> MediaItem {
        MediaItem(id: title, title: title, year: year, runtimeMinutes: runtime, overview: overview, progress: progress,
                  resumeSeconds: progress.map { $0 * Double(FakeMovie.seconds) })
    }
}
