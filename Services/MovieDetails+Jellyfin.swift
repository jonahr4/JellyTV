import Foundation
import JellyfinAPI

extension MovieDetails {
    init?(_ item: BaseItemDto, server: URL) {
        guard let movie = MediaItem(item, server: server) else { return nil }
        self.init(
            item: movie,
            rating: item.officialRating.flatMap { $0.isEmpty ? nil : $0 },
            genres: item.genres ?? [],
            versions: (item.mediaSources ?? []).compactMap(MovieVersion.init)
        )
    }
}

extension MovieVersion {
    init?(_ media: MediaSourceInfo) {
        guard let id = media.id else { return nil }
        let video = media.mediaStreams?.first { $0.type == .video }
        self.init(id: id, dynamicRange: video?.videoRangeType.flatMap(DynamicRange.init))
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
