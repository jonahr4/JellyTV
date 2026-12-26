/// Everything the page of a movie or an episode shows beyond what a card needs.
struct MovieDetails: Equatable, Sendable, Identifiable {
    var item: MediaItem
    var id: String { item.id }
    /// Such as "PG-13". Nil when Jellyfin doesn't know it.
    var rating: String?
    var genres: [String] = []
    /// The first one plays by default.
    var versions: [MovieVersion] = []
    var cast: [CastMember] = []
}

struct CastMember: Hashable, Sendable, Identifiable {
    /// Jellyfin's ID for the person.
    let id: String
    let name: String
    /// Who they play.
    var role: String?
    var photo: ItemImage?
}

/// One file of a movie. Some movies have several.
struct MovieVersion: Equatable, Sendable, Identifiable {
    enum DynamicRange: String, Sendable {
        case hdr = "HDR"
        case dolbyVision = "Dolby Vision"
    }

    let id: String
    /// Such as "4K Dolby Vision".
    var name = ""
    /// Such as "4K".
    var resolution: String?
    var width: Int?
    var height: Int?
    /// Such as "HEVC".
    var videoCodec: String?
    /// Such as "MKV".
    var container: String?
    /// Everything in the file, in bits per second.
    var bitrate: Int?
    /// In bytes.
    var size: Int?
    /// Nil for standard video.
    var dynamicRange: DynamicRange?
    var audioTracks: [AudioTrack] = []
    var defaultAudioID: Int?
    /// Only text subtitles. Pictures would have to be drawn onto the video.
    var subtitles: [SubtitleTrack] = []
}
