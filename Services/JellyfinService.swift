import Foundation

/// Everything the screens need from a server. Screens never see SDK types.
protocol JellyfinService: Sendable {
    func home() async throws -> HomeContent
    func movies() async throws -> [MediaItem]
}

enum JellyfinError: Error {
    case offline
}
