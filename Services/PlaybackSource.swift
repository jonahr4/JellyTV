import Foundation

/// A moment in playback, for keeping Jellyfin's resume position current.
struct PlaybackReport: Equatable, Sendable {
    enum Event: Sendable {
        case started, progress, stopped
    }

    let event: Event
    /// Always sent. Jellyfin marks a movie watched when a stop has no position.
    let seconds: Double
    let isPaused: Bool
}

struct AudioTrack: Equatable, Sendable, Identifiable {
    /// Jellyfin's stream index.
    let id: Int
    let name: String
}

/// What to open in the player, and how the server prepared it.
struct PlaybackSource: Equatable, Sendable {
    enum Method: String, Sendable {
        case directPlay = "Direct Play"
        /// New container, same video. Audio may be converted.
        case repackaged = "Repackaged"
        /// The video itself is re-encoded.
        case transcoded = "Transcoded"
    }

    let itemID: String
    let sourceID: String
    /// Ties the player to its job on the server.
    let sessionID: String?
    /// Contains the access token. Never log it.
    let url: URL
    let method: Method
    /// Jellyfin's names for why the file couldn't play as it is.
    var reasons: [String] = []
    /// Only filled when the player's own menu can't list them, which is whenever the server prepares the stream.
    var audioTracks: [AudioTrack] = []
    var audioTrackID: Int?
}
