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
    /// What the menu calls the original, such as "4K, 24.6 Mbps".
    var originalQuality: String?
    /// Worth offering, highest first.
    var lowerQualities: [StreamingQuality] = []
}

/// A lower quality to stream in. Bitrate alone tells them apart, so that is what gets saved.
struct StreamingQuality: Equatable, Sendable {
    let bitrate: Int
    let resolution: String
    /// The server shrinks anything wider.
    let maxWidth: Int

    static let all = [
        StreamingQuality(bitrate: 40_000_000, resolution: "4K", maxWidth: 3840),
        StreamingQuality(bitrate: 20_000_000, resolution: "1080p", maxWidth: 1920),
        StreamingQuality(bitrate: 10_000_000, resolution: "1080p", maxWidth: 1920),
        StreamingQuality(bitrate: 5_000_000, resolution: "720p", maxWidth: 1280),
        StreamingQuality(bitrate: 2_500_000, resolution: "480p", maxWidth: 854),
    ]

    static func matching(_ bitrate: Int?) -> StreamingQuality? {
        all.first { $0.bitrate == bitrate }
    }

    /// Anything lower makes the server re-encode the video. That gets HDR colors wrong unless Jellyfin's tone mapping
    /// is on, and the app can't tell, so HDR movies only play as they are.
    static func lower(than version: MovieVersion) -> [StreamingQuality] {
        guard let bitrate = version.bitrate, version.dynamicRange == nil else { return [] }
        // Some room, because files are rarely exactly 1920 wide.
        let width = (version.width ?? .max / 2) + 100
        return all.filter { $0.bitrate < bitrate && $0.maxWidth <= width }
    }

    static func name(_ quality: StreamingQuality?) -> String {
        guard let quality else { return "Original" }
        return "\(quality.resolution), \(FileFormat.bitrate(quality.bitrate))"
    }
}
