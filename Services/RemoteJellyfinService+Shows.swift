import Foundation
import JellyfinAPI

extension RemoteJellyfinService {
    func shows() async throws -> [MediaItem] {
        try await items { $0.includeItemTypes = [.series] }.compactMap { MediaItem($0, server: url) }
    }

    func show(_ id: String) async throws -> ShowDetails {
        async let info = send(Paths.getItem(itemID: id, userID: userID))
        async let seasons = seasons(of: id)
        async let upcoming = nextEpisode(of: id)
        let show = try await info
        guard let item = MediaItem(show, server: url) else { throw JellyfinError.notJellyfin }
        var details = try await ShowDetails(
            item: item, rating: show.officialRating.flatMap { $0.isEmpty ? nil : $0 }, genres: show.genres ?? [],
            seasons: seasons, cast: CastMember.all(show.people ?? [], server: url),
            // The page still lists episodes without it.
            next: try? upcoming
        )
        // Jellyfin has no next episode once everything is watched, so start over. Specials aren't the beginning.
        if details.next == nil, let first = details.seasons.first(where: { $0.number != 0 }) ?? details.seasons.first {
            details.next = try? await episodes(of: id, seasonID: first.id, limit: 1, fields: [.overview, .mediaSources])
                .first.flatMap { MovieDetails($0, server: url) }
        }
        return details
    }

    func episodes(of showID: String, in season: Season) async throws -> [MediaItem] {
        try await episodes(of: showID, seasonID: season.id).compactMap { MediaItem($0, server: url) }
    }

    func episode(after item: MediaItem) async throws -> MediaItem? {
        guard let current = item.episode else { return nil }
        // Jellyfin starts the list at this episode and carries on into later seasons.
        let following = try await episodes(of: current.showID, startingAt: item.id)
            .compactMap { MediaItem($0, server: url) }
            .drop { $0.id != item.id }.dropFirst()
        // Specials can sit anywhere in the order. They only lead to each other.
        return following.first { ($0.episode?.season == 0) == (current.season == 0) }
    }

    /// The next episode of each show being watched. Ones already started are in Continue Watching instead.
    func nextUp() async throws -> [MediaItem] {
        let result = try await send(Paths.getNextUp(parameters: .init(
            userID: userID, limit: 20, fields: [.overview], enableResumable: false
        )))
        return (result.items ?? []).compactMap { MediaItem($0, server: url) }
    }

    private func nextEpisode(of showID: String) async throws -> MovieDetails? {
        let result = try await send(Paths.getNextUp(parameters: .init(
            userID: userID, limit: 1, fields: [.overview, .mediaSources], seriesID: showID, enableResumable: true
        )))
        return result.items?.first.flatMap { MovieDetails($0, server: url) }
    }

    private func seasons(of showID: String) async throws -> [Season] {
        let result = try await send(Paths.getSeasons(seriesID: showID, parameters: .init(userID: userID, isMissing: false)))
        let seasons = (result.items ?? []).compactMap { season in
            season.id.map { Season(id: $0, name: season.name ?? "Season", number: season.indexNumber) }
        }
        // Specials go last.
        return seasons.filter { $0.number != 0 } + seasons.filter { $0.number == 0 }
    }

    private func episodes(
        of showID: String, seasonID: String? = nil, startingAt: String? = nil, limit: Int? = nil,
        fields: [ItemFields] = [.overview]
    ) async throws -> [BaseItemDto] {
        let result = try await send(Paths.getEpisodes(seriesID: showID, parameters: .init(
            userID: userID, fields: fields, seasonID: seasonID, isMissing: false, startItemID: startingAt, limit: limit
        )))
        // Jellyfin can list episodes it only knows about, with no file to play.
        return (result.items ?? []).filter { $0.locationType != .virtual }
    }
}
