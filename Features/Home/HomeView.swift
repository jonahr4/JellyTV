import SwiftUI

struct HomeView: View {
    let service: any JellyfinService
    @Environment(AppSettings.self) private var settings
    @State private var rows: [HomeRow] = []

    var body: some View {
        LoadedView({ try await service.home() }) { home in
            if home.isEmpty {
                ContentUnavailableView(
                    "Nothing Here Yet",
                    systemImage: "film",
                    description: Text("Movies and shows you add to Jellyfin appear here.")
                )
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 32) {
                        if !home.continueWatching.isEmpty {
                            MediaRow(title: "Continue Watching", items: home.continueWatching, shape: .wide)
                        }
                        if !home.nextUp.isEmpty {
                            MediaRow(title: "Next Up", items: home.nextUp, shape: .wide)
                        }
                        if !home.recentlyAdded.isEmpty, settings.showsRecentlyAdded {
                            MediaRow(title: home.newShows.isEmpty ? "Recently Added" : "Recently Added Movies", items: home.recentlyAdded)
                        }
                        if !home.newShows.isEmpty, settings.showsRecentlyAdded {
                            MediaRow(title: "Recently Added Shows", items: home.newShows)
                        }
                        ForEach(rows.filter(isShown)) { MediaRow(title: $0.title, items: $0.items) }
                    }
                }
                .scrollClipDisabled()
                .task {
                    // Home works without these, so a failure just leaves them out until next time.
                    if rows.isEmpty { rows = (try? await service.homeRows()) ?? [] }
                }
            }
        }
        .opensTitlesAndPeople(service)
    }

    private func isShown(_ row: HomeRow) -> Bool {
        switch row.kind {
        case .suggestion: settings.showsSuggestions
        case .genre: settings.showsGenres
        }
    }
}
