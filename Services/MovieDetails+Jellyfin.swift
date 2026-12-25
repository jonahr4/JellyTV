import Foundation
import JellyfinAPI

extension MovieDetails {
    init?(_ item: BaseItemDto, server: URL) {
        guard let movie = MediaItem(item, server: server) else { return nil }
        self.init(
            item: movie,
            rating: item.officialRating.flatMap { $0.isEmpty ? nil : $0 },
            genres: item.genres ?? [],
            versions: MovieVersion.all(item.mediaSources ?? []),
            cast: CastMember.all(item.people ?? [], server: server)
        )
    }
}

extension CastMember {
    /// Actors only, in billing order. Someone with two roles is listed once.
    static func all(_ people: [BaseItemPerson], server: URL) -> [CastMember] {
        var seen = Set<String>()
        return people.filter { $0.type == .actor || $0.type == .guestStar }.compactMap { person in
            guard let id = person.id, let name = person.name, seen.insert(id).inserted else { return nil }
            return CastMember(
                id: id, name: name, role: person.role.flatMap { $0.isEmpty ? nil : $0 },
                photo: ItemImage(server: server, id: id, type: "Primary", tag: person.primaryImageTag)
            )
        }
    }
}

extension MovieVersion {
    init?(_ media: MediaSourceInfo) {
        guard let id = media.id else { return nil }
        let video = media.mediaStreams?.first { $0.type == .video }
        let range = video?.videoRangeType.flatMap(DynamicRange.init)
        let streams = media.mediaStreams ?? []
        self.init(
            id: id,
            name: [video.flatMap(Self.resolution), range?.rawValue].compactMap(\.self).joined(separator: " "),
            dynamicRange: range,
            audioTracks: AudioTrack.all(in: media),
            defaultAudioID: media.defaultAudioStreamIndex,
            subtitles: streams.filter { $0.type == .subtitle && $0.isTextSubtitleStream == true }.compactMap { stream in
                stream.index.map {
                    SubtitleTrack(id: $0, name: stream.displayTitle ?? stream.language ?? "Subtitles \($0)", language: stream.language)
                }
            }
        )
    }

    /// Falls back to the file's own name when two versions would look the same.
    static func all(_ sources: [MediaSourceInfo]) -> [MovieVersion] {
        let versions = sources.compactMap(MovieVersion.init)
        return versions.map { version in
            guard version.name.isEmpty || versions.count(where: { $0.name == version.name }) > 1 else { return version }
            var version = version
            version.name = sources.first { $0.id == version.id }?.name ?? version.name
            return version
        }
    }

    /// Goes by width too, because widescreen movies have fewer lines.
    private static func resolution(_ video: MediaStream) -> String? {
        guard let width = video.width, let height = video.height else { return nil }
        if width >= 3200 || height >= 1800 { return "4K" }
        if width >= 1700 || height >= 900 { return "1080p" }
        if width >= 1100 || height >= 650 { return "720p" }
        return "SD"
    }
}

extension AudioTrack {
    static func all(in media: MediaSourceInfo) -> [AudioTrack] {
        (media.mediaStreams ?? []).filter { $0.type == .audio }.compactMap { stream in
            stream.index.map {
                AudioTrack(id: $0, name: stream.displayTitle ?? stream.language ?? "Track \($0)", language: stream.language)
            }
        }
    }
}

private extension MovieVersion.DynamicRange {
    /// Names what the Apple TV shows, which isn't always everything in the file.
    init?(_ range: VideoRangeType) {
        switch range {
        case .dovi, .doviWithHDR10, .doviWithHLG, .doviWithSDR, .doviWithHDR10Plus: self = .dolbyVision
        // Apple TV can't use the second layer, so these play as HDR10.
        case .doviWithEL, .doviWithELHDR10Plus, .hdr10, .hdr10Plus, .hlg: self = .hdr
        case .sdr, .doviInvalid, .unknown: return nil
        }
    }
}
