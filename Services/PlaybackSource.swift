import Foundation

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
}
