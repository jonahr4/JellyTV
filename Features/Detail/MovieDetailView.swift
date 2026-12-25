import SwiftUI

struct MovieDetailView: View {
    let service: any JellyfinService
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

    init(item: MediaItem, service: any JellyfinService) {
        self.service = service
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
            guard let found = try? await service.related(to: item.id) else { return }
            withAnimation { related = found }
        }
        .fullScreenCover(item: $playback) { playback in
            PlayerView(item: item, startingAt: playback.start, choices: resolvedChoices, service: service) { await refresh() }
        }
        .fullScreenCover(isPresented: $showsOverview) { OverviewView(item: item, version: version) }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 24) {
            MovieTitle(item: item)
            Text(summary)
            .font(.callout)
            .foregroundStyle(.secondary)
            .frame(maxWidth: 1000, alignment: .leading)
            if let version { FileSummary(version: version, audio: audio) }
            if !item.overview.isEmpty {
                Button { showsOverview = true } label: {
                    Text(item.overview)
                        .font(.body)
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(OverviewButtonStyle())
                .frame(maxWidth: 1000)
                .focused($focus, equals: .overview)
                .accessibilityHint("Shows the full description")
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

/// The movie's own logo, or its name when there isn't one.
private struct MovieTitle: View {
    let item: MediaItem
    @Environment(\.displayScale) private var scale
    private static let size = CGSize(width: 760, height: 240)

    var body: some View {
        if let logo = item.logo {
            ServerImage(
                url: logo.fitting(width: Int(Self.size.width * scale), height: Int(Self.size.height * scale)), fills: false
            ) { name }
            .frame(width: Self.size.width, height: Self.size.height, alignment: .bottomLeading)
            .accessibilityElement()
            .accessibilityLabel(item.title)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("detail.title")
        } else {
            name.accessibilityIdentifier("detail.title")
        }
    }

    private var name: some View {
        Text(item.title).font(.largeTitle).bold().lineLimit(2)
    }
}

/// Fills the screen, darkened where the text sits.
private struct Backdrop: View {
    let item: MediaItem

    var body: some View {
        Artwork(item: item, shape: .backdrop)
            .overlay { BackdropShade() }
    }
}

struct BackdropShade: View {
    var body: some View {
        ZStack {
            LinearGradient(
                stops: [.init(color: .black.opacity(0.85), location: 0), .init(color: .clear, location: 0.7)],
                startPoint: .leading, endPoint: .trailing
            )
            LinearGradient(
                stops: [.init(color: .clear, location: 0.35), .init(color: .black.opacity(0.8), location: 1)],
                startPoint: .top, endPoint: .bottom
            )
        }
    }
}

/// Looks like text until it has focus.
private struct OverviewButtonStyle: ButtonStyle {
    @Environment(\.isFocused) private var isFocused

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(20)
            .background(.white.opacity(isFocused ? 0.2 : 0), in: .rect(cornerRadius: 16))
            .padding(-20)
            .scaleEffect(isFocused && !configuration.isPressed ? 1.02 : 1)
            .animation(.easeOut(duration: 0.2), value: isFocused)
    }
}

/// The whole description, with everything known about the file.
private struct OverviewView: View {
    let item: MediaItem
    let version: MovieVersion?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                Text(item.title).font(.title2).bold()
                Text(item.overview).font(.body)
                if let version { FileDetails(version: version).padding(.top, 16) }
            }
            .frame(maxWidth: 1100, alignment: .leading)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 60)
            .focusable()
        }
        .presentationBackground(.ultraThinMaterial)
    }
}
