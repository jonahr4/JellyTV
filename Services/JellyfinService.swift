import Foundation

/// Everything the screens need from a server. Screens never see SDK types.
protocol JellyfinService: Sendable {
    /// Checks that the server is there and supported. Works without signing in.
    func server() async throws -> ServerInfo
    /// Asks for a code that someone approves on another device.
    func startQuickConnect() async throws -> QuickConnectRequest
    /// Nil until the code is approved.
    func finishQuickConnect(_ request: QuickConnectRequest) async throws -> Session?

    func signIn(username: String, password: String) async throws -> Session
    /// Who is signed in.
    func userName() async throws -> String
    /// Ends the session on the server.
    func signOut() async throws

    func home() async throws -> HomeContent
    /// More rows for Home, based on what has been watched. Slower than `home()`.
    func homeRows() async throws -> [HomeRow]
    func movies() async throws -> [MediaItem]
    func shows() async throws -> [MediaItem]
    func show(_ id: String) async throws -> ShowDetails
    func episodes(of showID: String, in season: Season) async throws -> [MediaItem]
    /// Nil after the last one, and for anything that isn't an episode.
    func episode(after item: MediaItem) async throws -> MediaItem?
    /// One movie or episode with its current progress and everything its page shows.
    func details(_ id: String) async throws -> MovieDetails
    /// Others of the same kind in the library, best match first.
    func related(to item: MediaItem) async throws -> [MediaItem]
    /// Movies and shows.
    func titles(with person: CastMember) async throws -> [MediaItem]
    func playback(for itemID: String, choices: PlaybackChoices) async throws -> PlaybackSource
    /// Changes only the signed-in user's own progress.
    func report(_ report: PlaybackReport, for source: PlaybackSource) async throws
    /// Stops the server's repackaging or transcoding job.
    func endJob(for source: PlaybackSource) async throws
}

struct ServerInfo: Equatable, Sendable {
    let name: String
    let version: String
}

struct QuickConnectRequest: Equatable, Sendable {
    let code: String
    let secret: String
}

enum JellyfinError: Error, Equatable {
    /// Nothing answered, or the server is still starting.
    case offline
    /// Something answered, but it isn't Jellyfin.
    case notJellyfin
    case unsupportedVersion(String)
    case notSignedIn
    case quickConnectOff
    case codeExpired
    case wrongPassword
    /// The server has no way to make this file playable.
    case cannotPlay
}
