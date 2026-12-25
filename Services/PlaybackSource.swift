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

struct AudioTrack: Hashable, Sendable, Identifiable {
    /// Jellyfin's stream index.
    let id: Int
    let name: String
    /// Three letters, such as "eng". Nil when the file doesn't say.
    var language: String?
}

struct SubtitleTrack: Hashable, Sendable, Identifiable {
    /// Jellyfin's stream index.
    let id: Int
    let name: String
    var language: String?
}

/// What someone picked before or during a movie. Anything nil is left to Jellyfin.
struct PlaybackChoices: Equatable, Sendable {
    enum Subtitles: Hashable, Sendable {
        case off
        /// The position among the version's text subtitles, which is the order the player lists them in.
        case track(Int)
    }

    var versionID: String?
    var audioTrackID: Int?
    var subtitles: Subtitles?
    /// In bits per second. Nil plays the original.
    var maxBitrate: Int?
    /// Asks for AAC, for movies whose Dolby stream won't start.
    var simpleAudio = false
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
    /// Lower bitrates worth offering, highest first.
    var lowerBitrates: [Int] = []
}

enum StreamingQuality {
    static let bitrates = [40_000_000, 20_000_000, 10_000_000, 5_000_000, 2_500_000]

    /// Anything lower makes the server re-encode the video. That gets HDR colors wrong unless Jellyfin's tone mapping
    /// is on, and the app can't tell, so HDR movies only play as they are.
    static func lower(than bitrate: Int?, isHDR: Bool) -> [Int] {
        guard let bitrate, !isHDR else { return [] }
        return bitrates.filter { $0 < bitrate }
    }

    static func name(_ bitrate: Int?) -> String {
        guard let bitrate else { return "Original" }
        return "\((Double(bitrate) / 1_000_000).formatted()) Mbps"
    }
}
