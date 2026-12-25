import Foundation
import JellyfinAPI

extension MediaItem {
    /// Nil only when Jellyfin sends no ID, since nothing could open or play it.
    init?(_ item: BaseItemDto) {
        guard let id = item.id else { return nil }
        let position = Double(item.userData?.playbackPositionTicks ?? 0)
        let runtime = Double(item.runTimeTicks ?? 0)
        self.init(
            id: id,
            title: item.name ?? "Untitled",
            year: item.productionYear,
            runtimeMinutes: runtime > 0 ? max(1, Int((runtime / Self.ticksPerMinute).rounded())) : nil,
            overview: item.overview ?? "",
            progress: position > 0 && runtime > 0 ? min(position / runtime, 1) : nil,
            resumeSeconds: position > 0 ? position / Self.ticksPerSecond : nil
        )
    }

    /// Jellyfin counts time in ten-millionths of a second.
    static let ticksPerSecond = 10_000_000.0
    private static let ticksPerMinute = ticksPerSecond * 60
}
