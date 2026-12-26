import SwiftUI

/// A show, with its episodes one season at a time.
struct ShowDetailView: View {
    let service: any JellyfinService
    @Environment(AppSettings.self) private var settings
    /// Starts with what the card knew, so the page opens right away.
    @State private var details: ShowDetails
    @State private var season: Season?
    /// By season, so going back to one shows it right away.
    @State private var episodes: [Season.ID: [MediaItem]] = [:]
    @State private var related: [MediaItem] = []
    @State private var playing: MovieDetails?
    /// Goes up after watching something, to load what changed.
    @State private var visits = 0
    @State private var scrolled = 0.0
    @State private var showsOverview = false
    @FocusState private var focus: Focus?

    private enum Focus {
        case play, overview
    }

    private struct Request: Equatable {
        let season: Season?
        let visits: Int
    }

    init(item: MediaItem, service: any JellyfinService) {
        self.service = service
        _details = State(initialValue: ShowDetails(item: item))
    }

    private var item: MediaItem { details.item }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                header
                    .frame(maxWidth: .infinity, alignment: .leading)
                    // Leaves the seasons and the tops of the episodes showing, so it's clear there is more.
                    .containerRelativeFrame(.vertical, alignment: .bottomLeading) { height, _ in height - 200 }
                if !details.seasons.isEmpty { seasonsAndEpisodes }
                if !related.isEmpty { MediaRow(title: "Related", items: related) }
                if !details.cast.isEmpty { CastRow(cast: details.cast) }
            }
        }
        .scrollClipDisabled()
        .onScrollGeometryChange(for: Double.self) { min(max($0.contentOffset.y / 700, 0), 1) } action: { scrolled = $1 }
        .background { Backdrop(item: item).overlay(.black.opacity(scrolled * 0.7)).ignoresSafeArea() }
        .environment(\.colorScheme, .dark)
        .toolbar(.hidden, for: .tabBar)
        .defaultFocus($focus, .play)
        .task(id: visits) { await refresh() }
        .task(id: Request(season: season, visits: visits)) {
            guard let season, let found = try? await service.episodes(of: item.id, in: season) else { return }
            withAnimation { episodes[season.id] = found }
        }
        .task {
            // The page works without this row, so a failure just leaves it out.
            guard let found = try? await service.related(to: item) else { return }
            withAnimation { related = found }
        }
        .fullScreenCover(item: $playing) { episode in
            PlayerView(
                item: episode.item, startingAt: episode.item.resumeSeconds,
                choices: episode.versions.first.map { settings.applied(to: PlaybackChoices(), for: $0) } ?? PlaybackChoices(),
                service: service, settings: settings
            ) {
                // Whatever was watched last decides which season to show.
                season = nil
                visits += 1
            }
        }
        .fullScreenCover(isPresented: $showsOverview) { OverviewView(item: item, version: nil) }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 24) {
            TitleArt(title: item.title, logo: item.logo)
            Text(summary)
                .font(.callout)
                .foregroundStyle(.secondary)
                .frame(maxWidth: 1000, alignment: .leading)
            if !item.overview.isEmpty {
                OverviewButton(text: item.overview) { showsOverview = true }
                    .focused($focus, equals: .overview)
            }
            // Always there, so focus has somewhere to land while the episodes load.
            Button(playTitle, systemImage: "play.fill") { playing = details.next }
                .focused($focus, equals: .play)
                .padding(.top, 12)
        }
        .padding(.bottom, 20)
        .focusSection()
        .defaultFocus($focus, .play, priority: .userInitiated)
    }

    private var playTitle: String {
        guard let next = details.next?.item else { return "Play" }
        return [next.resumeSeconds == nil ? "Play" : "Resume", next.episode?.code].compactMap(\.self).joined(separator: " ")
    }

    private var summary: String {
        let regular = details.seasons.count { $0.number != 0 }
        let seasons = regular == 0 ? nil : regular == 1 ? "1 season" : "\(regular) seasons"
        return [item.detailText, seasons, details.rating, details.genres.prefix(3).joined(separator: ", ")]
            .compactMap(\.self).filter { !$0.isEmpty }.joined(separator: "  ·  ")
    }

    private var seasonsAndEpisodes: some View {
        VStack(alignment: .leading, spacing: 12) {
            if details.seasons.count > 1 {
                SeasonPicker(seasons: details.seasons, selection: $season)
            } else {
                Text(details.seasons[0].name).font(.headline)
            }
            EpisodeRow(episodes: season.flatMap { episodes[$0.id] }, startsAt: details.next?.item.id)
                // A new season starts from its own beginning.
                .id(season)
        }
    }

    /// Keeps what is already on screen when the server can't be reached.
    private func refresh() async {
        guard let updated = try? await service.show(item.id) else {
            if season == nil { season = details.seasons.first }
            return
        }
        withAnimation {
            details = updated
            if season == nil || !updated.seasons.contains(where: { $0.id == season?.id }) {
                season = updated.seasons.first { $0.id == updated.next?.item.episode?.seasonID } ?? updated.seasons.first
            }
        }
    }
}

private struct SeasonPicker: View {
    let seasons: [Season]
    @Binding var selection: Season?

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 44) {
                ForEach(seasons) { season in
                    let isSelected = season.id == selection?.id
                    Button { selection = season } label: {
                        Text(season.name)
                            .font(.callout)
                            .fontWeight(isSelected ? .bold : .regular)
                            .opacity(isSelected ? 1 : 0.6)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(.vertical, 12)
        }
        .scrollClipDisabled()
        .focusSection()
    }
}

private struct EpisodeRow: View {
    /// Nil while loading.
    let episodes: [MediaItem]?
    /// The row opens scrolled to this one.
    let startsAt: MediaItem.ID?

    var body: some View {
        if let episodes, episodes.isEmpty {
            Text("No episodes in this season.").font(.callout).foregroundStyle(.secondary).padding(.vertical, 28)
        } else {
            ScrollViewReader { reader in
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .top, spacing: 48) {
                        ForEach(episodes ?? []) { MediaCard(item: $0, shape: .wide, isInItsShow: true) }
                    }
                    .padding(.vertical, 28)
                }
                .scrollClipDisabled()
                .onChange(of: episodes == nil, initial: true) {
                    if let startsAt { reader.scrollTo(startsAt, anchor: .leading) }
                }
            }
            // Holds its place while loading, so the rows below don't jump.
            .frame(minHeight: 420, alignment: .top)
            .focusSection()
        }
    }
}
