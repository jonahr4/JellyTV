import Foundation

/// Everything the screens need from a server. Screens never see SDK types.
protocol JellyfinService: Sendable {
    /// Checks that the server is there and supported. Works without signing in.
    func server() async throws -> ServerInfo
    func home() async throws -> HomeContent
    func movies() async throws -> [MediaItem]
}

struct ServerInfo: Equatable, Sendable {
    let name: String
    let version: String
}

enum JellyfinError: Error, Equatable {
    /// Nothing answered, or the server is still starting.
    case offline
    /// Something answered, but it isn't Jellyfin.
    case notJellyfin
    case unsupportedVersion(String)
    case notSignedIn
}
