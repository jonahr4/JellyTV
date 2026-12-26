import Foundation

/// A movie, a show, or one episode.
struct MediaItem: Identifiable, Hashable, Sendable {
    enum Kind: Hashable, Sendable {
        case movie, show
        case episode(EpisodeInfo)
    }

    let id: String
    let title: String
    /// Nil when Jellyfin doesn't know it.
    let year: Int?
    let runtimeMinutes: Int?
    let overview: String
    var kind = Kind.movie
    /// Watched to the end. For a show, every episode.
    var isWatched = false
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
    /// The movie's or show's name in its own lettering.
    var logo: ItemImage?

    var episode: EpisodeInfo? {
        if case .episode(let info) = kind { info } else { nil }
    }

    /// What someone would look for on a shelf. An episode goes by its show.
    var shelfTitle: String { episode?.showTitle ?? title }

    /// The line under the title on a card.
    var shelfDetail: String? {
        guard let episode else { return remainingText ?? year.map(String.init) }
        return [episode.code, remainingText ?? title].compactMap(\.self).joined(separator: "  ·  ")
    }

    var runtimeText: String? {
        guard let runtimeMinutes else { return nil }
        let (hours, minutes) = runtimeMinutes.quotientAndRemainder(dividingBy: 60)
        if hours == 0 { return "\(minutes) min" }
        return minutes == 0 ? "\(hours) hr" : "\(hours) hr \(minutes) min"
    }

    /// Year and length, or the episode's place in its show. Leaves out whatever is missing.
    var detailText: String {
        [episode.map(\.place) ?? year.map(String.init), runtimeText].compactMap(\.self).joined(separator: "  ·  ")
    }

    var remainingText: String? {
        guard let progress, let runtimeMinutes else { return nil }
        return "\(Int((Double(runtimeMinutes) * (1 - progress)).rounded())) min left"
    }
}

struct HomeContent: Equatable, Sendable {
    /// Movies and episodes.
    var continueWatching: [MediaItem]
    /// The next episode of each show being watched.
    var nextUp: [MediaItem] = []
    /// Movies only.
    var recentlyAdded: [MediaItem]
    /// Shows with the newest episodes first.
    var newShows: [MediaItem] = []

    var isEmpty: Bool { continueWatching.isEmpty && nextUp.isEmpty && recentlyAdded.isEmpty && newShows.isEmpty }
}
