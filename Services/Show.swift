/// Where an episode belongs.
struct EpisodeInfo: Hashable, Sendable {
    let showID: String
    let showTitle: String
    var seasonID: String?
    /// Zero for specials. Nil when Jellyfin doesn't know it.
    var season: Int?
    var number: Int?
    /// The last episode, when one file holds several.
    var lastNumber: Int?

    private var numbers: String? {
        number.map { first in
            lastNumber.flatMap { $0 > first ? "\(first)-\($0)" : nil } ?? String(first)
        }
    }

    /// Such as "S2, E5".
    var code: String? {
        let parts = [season.map { $0 == 0 ? "Special" : "S\($0)" }, numbers.map { "E\($0)" }].compactMap(\.self)
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    /// Such as "Season 2, Episode 5".
    var place: String? {
        let parts = [season.map { $0 == 0 ? "Specials" : "Season \($0)" }, numbers.map { "Episode \($0)" }].compactMap(\.self)
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    /// Such as "5. ", for a list that already says which season it is.
    var listPrefix: String { numbers.map { "\($0). " } ?? "" }
}

struct Season: Hashable, Sendable, Identifiable {
    let id: String
    let name: String
    /// Zero for specials.
    var number: Int?
}

/// Everything the show page needs apart from the episodes, which load one season at a time.
struct ShowDetails: Equatable, Sendable {
    var item: MediaItem
    var rating: String?
    var genres: [String] = []
    var seasons: [Season] = []
    var cast: [CastMember] = []
    /// What Play starts: the episode someone is partway through, then the next new one, then the first.
    var next: MovieDetails?
}

extension MediaItem {
    /// Enough of an episode's show to open its page, which then loads the rest.
    var show: MediaItem? {
        episode.map {
            MediaItem(
                id: $0.showID, title: $0.showTitle, year: nil, runtimeMinutes: nil, overview: "", kind: .show,
                poster: poster, backdrop: backdrop, logo: logo
            )
        }
    }
}
