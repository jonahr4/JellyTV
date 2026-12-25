import Foundation
import JellyfinAPI

extension MediaItem {
    /// Nil only when Jellyfin sends no ID, since nothing could open or play it.
    init?(_ item: BaseItemDto, server: URL) {
        guard let id = item.id else { return nil }
        let image = { (type: String, tag: String?) in
            tag.map { tag in
                ItemImage(url: server.appending(path: "Items/\(id)/Images/\(type)").appending(queryItems: [.init(name: "tag", value: tag)]))
            }
        }
        let backdrop = image("Backdrop", item.backdropImageTags?.first)
        let position = Double(item.userData?.playbackPositionTicks ?? 0)
        let runtime = Double(item.runTimeTicks ?? 0)
        self.init(
            id: id,
            title: item.name ?? "Untitled",
            year: item.productionYear,
            runtimeMinutes: runtime > 0 ? max(1, Int((runtime / Self.ticksPerMinute).rounded())) : nil,
            overview: item.overview ?? "",
            progress: position > 0 && runtime > 0 ? min(position / runtime, 1) : nil,
            resumeSeconds: position > 0 ? position / Self.ticksPerSecond : nil,
            poster: image("Primary", item.imageTags?["Primary"]),
            wideImage: image("Thumb", item.imageTags?["Thumb"]) ?? backdrop,
            backdrop: backdrop,
            logo: image("Logo", item.imageTags?["Logo"])
        )
    }

    /// Jellyfin counts time in ten-millionths of a second.
    static let ticksPerSecond = 10_000_000.0
    private static let ticksPerMinute = ticksPerSecond * 60
}
