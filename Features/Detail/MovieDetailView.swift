import SwiftUI

/// A movie, or one episode of a show.
struct MovieDetailView: View {
    let service: any JellyfinService
    private let linksToShow: Bool
    @Environment(AppSettings.self) private var settings
    /// Starts with what the card knew, so the page opens right away.
    @State private var details: MovieDetails
    @State private var playback: Playback?
    @State private var choices = PlaybackChoices()
    @State private var related: [MediaItem] = []
    /// From 0 at the top to 1 once the rows are up.
    @State private var scrolled = 0.0
    @State private var showsOverview = false
    @FocusState private var focus: Focus?

    private struct Playback: Identifiable {
        let id = UUID()
        let start: Double?
    }

    private enum Focus {
        case play, startOver, overview
    }

    init(item: MediaItem, linksToShow: Bool = true, service: any JellyfinService) {
        self.service = service
        self.linksToShow = linksToShow
        _details = State(initialValue: MovieDetails(item: item))
    }

    private var item: MediaItem { details.item }
    /// The track that will play.
    private var audio: AudioTrack? {
        let id = resolvedChoices.audioTrackID ?? version?.defaultAudioID
        return version?.audioTracks.first { $0.id == id } ?? version?.audioTracks.first
    }
    private var hasRows: Bool { !related.isEmpty || !details.cast.isEmpty }
    private var version: MovieVersion? {
        details.versions.first { $0.id == choices.versionID } ?? details.versions.first
    }

    /// Names the version on screen, since Jellyfin's own pick can be a different file, and fills in from Settings.
    private var resolvedChoices: PlaybackChoices {
        version.map { settings.applied(to: choices, for: $0) } ?? choices
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                header
                    .frame(maxWidth: .infinity, alignment: .leading)
                    // Leaves the next row peeking in, so it's clear there is more.
                    .containerRelativeFrame(.vertical, alignment: .bottomLeading) { height, _ in height - (hasRows ? 90 : 0) }
                if !related.isEmpty { MediaRow(title: "Related", items: related) }
                if !details.cast.isEmpty { CastRow(cast: details.cast) }
            }
        }
        .scrollClipDisabled()
        .onScrollGeometryChange(for: Double.self) { min(max($0.contentOffset.y / 700, 0), 1) } action: { scrolled = $1 }
        // Quiets the picture once rows cover it.
        .background { Backdrop(item: item).overlay(.black.opacity(scrolled * 0.7)).ignoresSafeArea() }
        // The page is always a picture with light text over it.
        .environment(\.colorScheme, .dark)
        .toolbar(.hidden, for: .tabBar)
        .defaultFocus($focus, .play)
        .task { await refresh() }
        .task {
            // The page works without this row, so a failure just leaves it out.
            // An episode's relatives are on its show's page.
            guard item.episode == nil, let found = try? await service.related(to: item) else { return }
            withAnimation { related = found }
        }
        .fullScreenCover(item: $playback) { playback in
            PlayerView(item: item, startingAt: playback.start, choices: resolvedChoices, service: service, settings: settings) { await refresh() }
        }
        .fullScreenCover(isPresented: $showsOverview) { OverviewView(item: item, version: version) }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 24) {
            TitleArt(title: item.shelfTitle, logo: item.logo)
            if item.episode != nil {
                Text(item.title).font(.title3).bold().lineLimit(2)
                    .accessibilityIdentifier("detail.episode")
            }
            Text(summary)
            .font(.callout)
            .foregroundStyle(.secondary)
            .frame(maxWidth: 1000, alignment: .leading)
            if let version { FileSummary(version: version, audio: audio) }
            if !item.overview.isEmpty {
                OverviewButton(text: item.overview) { showsOverview = true }
                    .focused($focus, equals: .overview)
            }
            HStack(spacing: 32) {
                Button(item.resumeSeconds == nil ? "Play" : "Resume", systemImage: "play.fill") {
                    playback = Playback(start: item.resumeSeconds)
                }
                .focused($focus, equals: .play)
                if item.resumeSeconds != nil {
                    Button("Start Over", systemImage: "arrow.counterclockwise") {
                        playback = Playback(start: nil)
                    }
                    .focused($focus, equals: .startOver)
                }
                if let version { ChoiceMenus(versions: details.versions, version: version, choices: $choices, resolved: resolvedChoices) }
                if linksToShow, let show = item.show {
                    NavigationLink(value: show) { Label("Go to Show", systemImage: "tv") }
                }
            }
            .padding(.top, 12)
            // Coming from above or below lands on Play, not on whichever button is closest.
            .focusSection()
            .defaultFocus($focus, .play, priority: .userInitiated)
        }
        .padding(.bottom, 20)
        .focusSection()
    }

    private var summary: String {
        [item.detailText, details.rating, details.genres.prefix(3).joined(separator: ", ")]
            .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: "  ·  ")
    }

    /// Keeps what is already on screen when the server can't be reached.
    private func refresh() async {
        guard let updated = try? await service.details(item.id) else { return }
        withAnimation { details = updated }
    }
}
