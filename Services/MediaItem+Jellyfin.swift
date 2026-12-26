import Foundation
import JellyfinAPI

extension ItemImage {
    /// Nil without a tag, which means the server has no such picture.
    init?(server: URL, id: String, type: String, tag: String?) {
        guard let tag else { return nil }
        url = server.appending(path: "Items/\(id)/Images/\(type)").appending(queryItems: [URLQueryItem(name: "tag", value: tag)])
    }
}

extension MediaItem {
    /// Nil only when Jellyfin sends no ID, since nothing could open or play it.
    init?(_ item: BaseItemDto, server: URL) {
        guard let id = item.id else { return nil }
        let image = { ItemImage(server: server, id: id, type: $0, tag: $1) }
        // An episode borrows whatever it lacks from its show.
        let parent = { (parentID: String?, type: String, tag: String?) in
            parentID.flatMap { ItemImage(server: server, id: $0, type: type, tag: tag) }
        }
        let isEpisode = item.type == .episode
        let backdrop = image("Backdrop", item.backdropImageTags?.first)
            ?? parent(item.parentBackdropItemID, "Backdrop", item.parentBackdropImageTags?.first)
        let primary = image("Primary", item.imageTags?["Primary"])
        let thumb = image("Thumb", item.imageTags?["Thumb"]) ?? parent(item.parentThumbItemID, "Thumb", item.parentThumbImageTag)
        let position = Double(item.userData?.playbackPositionTicks ?? 0)
        let runtime = Double(item.runTimeTicks ?? 0)
        self.init(
            id: id,
            title: item.name ?? "Untitled",
            year: item.productionYear,
            // A show's length is only an average, which says nothing useful.
            runtimeMinutes: runtime > 0 && item.type != .series ? max(1, Int((runtime / Self.ticksPerMinute).rounded())) : nil,
            overview: item.overview ?? "",
            kind: Self.kind(item),
            isWatched: item.userData?.isPlayed == true,
            progress: position > 0 && runtime > 0 ? min(position / runtime, 1) : nil,
            resumeSeconds: position > 0 ? position / Self.ticksPerSecond : nil,
            // An episode's own picture is a wide still.
            poster: isEpisode ? parent(item.seriesID, "Primary", item.seriesPrimaryImageTag) : primary,
            wideImage: (isEpisode ? primary : nil) ?? thumb ?? backdrop,
            backdrop: backdrop,
            logo: image("Logo", item.imageTags?["Logo"]) ?? parent(item.parentLogoItemID, "Logo", item.parentLogoImageTag)
        )
    }

    private static func kind(_ item: BaseItemDto) -> Kind {
        switch item.type {
        case .series: return .show
        case .episode:
            // Without its show, an episode still plays like a movie.
            guard let showID = item.seriesID else { return .movie }
            return .episode(EpisodeInfo(
                showID: showID, showTitle: item.seriesName ?? "Untitled", seasonID: item.seasonID,
                season: item.parentIndexNumber, number: item.indexNumber, lastNumber: item.indexNumberEnd
            ))
        default: return .movie
        }
    }

    /// Jellyfin counts time in ten-millionths of a second.
    static let ticksPerSecond = 10_000_000.0
    private static let ticksPerMinute = ticksPerSecond * 60
}
