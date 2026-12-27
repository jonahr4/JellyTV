import Foundation

/// Made-up shows for the fake library: one partway through, and the rest with a next episode waiting.
extension FakeJellyfinService {
    func shows() async throws -> [MediaItem] {
        switch mode {
        case .library, .demo, .signIn, .waiting: Self.showList
        case .empty: []
        case .offline: throw JellyfinError.offline
        }
    }

    func show(_ id: String) async throws -> ShowDetails {
        guard let item = try await shows().first(where: { $0.id == id }) else { throw JellyfinError.notJellyfin }
        return ShowDetails(
            item: item, rating: "TV-14", genres: ["Drama", "Mystery"], seasons: Self.seasons(of: id), cast: Self.cast,
            next: Self.nextEpisode(of: id).map { MovieDetails(item: $0, versions: Self.versions($0.id)) }
        )
    }

    func episodes(of showID: String, in season: Season) async throws -> [MediaItem] {
        if mode == .offline { throw JellyfinError.offline }
        return Self.allEpisodes(of: showID).filter { $0.episode?.seasonID == season.id }
    }

    func episode(after item: MediaItem) async throws -> MediaItem? {
        guard let info = item.episode else { return nil }
        return Self.allEpisodes(of: info.showID)
            .filter { ($0.episode?.season == 0) == (info.season == 0) }
            .drop { $0.id != item.id }.dropFirst().first
    }

    static func nextEpisode(of showID: String) -> MediaItem? {
        let episodes = allEpisodes(of: showID).filter { $0.episode?.season != 0 }
        return episodes.first { $0.progress != nil } ?? episodes.first { !$0.isWatched } ?? episodes.first
    }

    static func allEpisodes(of showID: String?) -> [MediaItem] {
        guard let show = showList.first(where: { $0.id == showID }), let seasons = episodeTitles[show.id] else { return [] }
        let watched = watchedCounts[show.id] ?? 0
        var order = 0
        return seasons.flatMap { season, titles in
            titles.enumerated().map { index, title in
                if season > 0 { order += 1 }
                let isStarted = show.id == "The Cartographers" && order == watched + 1 && season > 0
                return updated(MediaItem(
                    id: "\(show.id) \(season)-\(index + 1)", title: title, year: show.year, runtimeMinutes: 44 + index * 3,
                    overview: "\(title) follows the crew as an old promise comes due and somebody has to answer for it.",
                    kind: .episode(EpisodeInfo(
                        showID: show.id, showTitle: show.title, seasonID: "\(show.id) \(season)", season: season, number: index + 1
                    )),
                    isWatched: season > 0 && order <= watched,
                    progress: isStarted ? 0.35 : nil, resumeSeconds: isStarted ? 0.35 * Double(FakeMovie.seconds) : nil
                ))
            }
        }
    }

    private static func seasons(of showID: String) -> [Season] {
        (episodeTitles[showID] ?? []).map { season, _ in
            Season(id: "\(showID) \(season)", name: season == 0 ? "Specials" : "Season \(season)", number: season)
        }
    }

    /// How many regular episodes start out watched.
    private static let watchedCounts = ["The Cartographers": 6, "Small Hours": 1, "Saltwater County": 2, "Signal Fires": 1, "Room Service": 1]

    private static let episodeTitles: [String: [(Int, [String])]] = [
        "The Cartographers": [
            (1, ["The Blank Page", "True North", "Scale", "A River Moves", "The Legend", "Edge of the Sheet"]),
            (2, ["New Ink", "Contour Lines", "The Disputed Island", "Projection", "Fold Here"]),
            (0, ["Making the Map"]),
        ],
        "Small Hours": [(1, ["Closing Time", "The Night Bus", "Four in the Morning", "First Light"])],
        "Saltwater County": [(1, ["Low Tide", "The Ferryman's Daughter", "Undertow"]), (2, ["Storm Season", "High Water"])],
        "Signal Fires": [(1, ["Smoke", "The Second Match", "Downwind", "Embers"])],
        "Room Service": [(1, ["Check-In", "Do Not Disturb", "The Tenth Floor"])],
    ]

    private static let showList: [MediaItem] = [
        ("The Cartographers", 2023, "A mapmaking crew charts a coastline that keeps changing overnight."),
        ("Small Hours", 2025, "Six strangers who work nights keep crossing paths before dawn."),
        ("Saltwater County", 2021, "A new sheriff inherits a harbor town and all of its grudges."),
        ("Signal Fires", 2024, "Two rival lookout towers share one mountain and one secret."),
        ("Room Service", 2022, "The night staff of a grand old hotel solve the problems guests never mention."),
    ].map { MediaItem(id: $0.0, title: $0.0, year: $0.1, runtimeMinutes: nil, overview: $0.2, kind: .show) }
}
