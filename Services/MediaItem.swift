import Foundation

struct MediaItem: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    /// Nil when Jellyfin doesn't know it.
    let year: Int?
    let runtimeMinutes: Int?
    let overview: String
    /// Fraction watched, from 0 to 1. Nil when playback hasn't started.
    var progress: Double?
    /// Where to resume. Nil when playback hasn't started.
    var resumeSeconds: Double?
    /// Nil when the server has none.
    var poster: ItemImage?
    /// A still or a title card, for wide cards.
    var wideImage: ItemImage?
    /// Fills the screen behind a movie's page.
    var backdrop: ItemImage?
    /// The movie's name in its own lettering.
    var logo: ItemImage?

    var runtimeText: String? {
        guard let runtimeMinutes else { return nil }
        let (hours, minutes) = runtimeMinutes.quotientAndRemainder(dividingBy: 60)
        if hours == 0 { return "\(minutes) min" }
        return minutes == 0 ? "\(hours) hr" : "\(hours) hr \(minutes) min"
    }

    /// Year and length, leaving out whatever is missing.
    var detailText: String {
        [year.map(String.init), runtimeText].compactMap(\.self).joined(separator: "  ·  ")
    }

    var remainingText: String? {
        guard let progress, let runtimeMinutes else { return nil }
        return "\(Int((Double(runtimeMinutes) * (1 - progress)).rounded())) min left"
    }
}

struct HomeContent: Equatable, Sendable {
    var continueWatching: [MediaItem]
    var recentlyAdded: [MediaItem]

    var isEmpty: Bool { continueWatching.isEmpty && recentlyAdded.isEmpty }
}
