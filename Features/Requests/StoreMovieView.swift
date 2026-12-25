import SwiftUI

/// A movie that can be requested, or is already on its way.
struct StoreMovieView: View {
    let store: any RequestService
    let service: any JellyfinService
    @State private var details: StoreDetails
    @State private var profile: QualityProfile?
    @State private var isRequesting = false
    @State private var problem: String?
    /// The same movie in the library, once it is there.
    @State private var owned: MediaItem?
    @FocusState private var isMainFocused: Bool

    init(movie: StoreMovie, store: any RequestService, service: any JellyfinService) {
        self.store = store
        self.service = service
        _details = State(initialValue: StoreDetails(movie: movie))
    }

    private var movie: StoreMovie { details.movie }

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text(movie.title).font(.largeTitle).bold().lineLimit(2)
                .accessibilityIdentifier("store.title")
            Text(summary).font(.callout).foregroundStyle(.secondary)
            Text(movie.overview).font(.body).lineLimit(5)
            if !details.cast.isEmpty {
                Text("Starring \(details.cast.formatted(.list(type: .and)))").font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            HStack(spacing: 32) { actions }
                .padding(.top, 12)
                .focusSection()
            // Keeps its space so the buttons don't jump.
            Text(problem ?? " ").font(.callout).foregroundStyle(.secondary)
        }
        .frame(maxWidth: 1000, maxHeight: .infinity, alignment: .bottomLeading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            StoreArtwork(movie: movie, shape: .backdrop).overlay { BackdropShade() }.ignoresSafeArea()
        }
        .environment(\.colorScheme, .dark)
        .toolbar(.hidden, for: .tabBar)
        .defaultFocus($isMainFocused, true)
        .task { await refresh() }
    }

    @ViewBuilder private var actions: some View {
        if let owned {
            NavigationLink(value: owned) { Label("Go to Movie", systemImage: "play.fill") }
                .focused($isMainFocused)
        } else if movie.status == .notRequested || movie.status == .declined {
            Button("Request", systemImage: "plus") { Task { await request() } }
                .disabled(isRequesting)
                .focused($isMainFocused)
            if details.profiles.count > 1 {
                Menu {
                    Picker("Quality", selection: $profile) {
                        Text("Server's Choice").tag(QualityProfile?.none)
                        ForEach(details.profiles) { Text($0.name).tag(Optional($0)) }
                    }
                } label: {
                    Label(profile?.name ?? "Quality", systemImage: "slider.horizontal.3")
                }
            }
        } else if let name = movie.status.name {
            // Focusable, so the page can still be left with the remote's Back button.
            Button(name, systemImage: movie.status.icon ?? "clock") {}
                .focused($isMainFocused)
        }
    }

    private var summary: String {
        let runtime = MediaItem(id: "", title: "", year: movie.year, runtimeMinutes: details.runtimeMinutes, overview: "").detailText
        let score = details.score.map { "\($0.formatted(.number.precision(.fractionLength(1)))) out of 10" }
        return [runtime, details.genres.prefix(3).joined(separator: ", "), score ?? ""].filter { !$0.isEmpty }.joined(separator: "  ·  ")
    }

    private func refresh() async {
        guard let found = try? await store.storeDetails(movie.id) else { return }
        let hadFocus = isMainFocused
        withAnimation { details = found }
        // The main button can be a different one now.
        if hadFocus { isMainFocused = true }
        if let id = found.movie.libraryID, let item = try? await service.details(id).item {
            withAnimation { owned = item }
            if hadFocus { isMainFocused = true }
        }
    }

    private func request() async {
        isRequesting = true
        defer { isRequesting = false }
        do {
            try await store.request(movie.id, profile: profile)
            problem = nil
            // Seerr decides whether someone has to approve it, so ask rather than guess.
            withAnimation { details.movie.status = .waitingForApproval }
            await refresh()
        } catch is CancellationError {
        } catch {
            problem = SeerrMessage.text(for: error)
            if error as? RequestError == .alreadyRequested { await refresh() }
        }
        isMainFocused = true
    }
}
