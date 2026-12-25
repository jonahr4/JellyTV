import SwiftUI

struct HomeView: View {
    let service: any JellyfinService
    @State private var rows: [HomeRow] = []

    var body: some View {
        LoadedView({ try await service.home() }) { home in
            if home.isEmpty {
                ContentUnavailableView(
                    "No Movies Yet",
                    systemImage: "film",
                    description: Text("Movies you add to Jellyfin appear here.")
                )
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 32) {
                        if !home.continueWatching.isEmpty {
                            MediaRow(title: "Continue Watching", items: home.continueWatching, shape: .wide)
                        }
                        if !home.recentlyAdded.isEmpty {
                            MediaRow(title: "Recently Added", items: home.recentlyAdded)
                        }
                        ForEach(rows) { MediaRow(title: $0.title, items: $0.items) }
                    }
                }
                .scrollClipDisabled()
                .task {
                    // Home works without these, so a failure just leaves them out until next time.
                    if rows.isEmpty { rows = (try? await service.homeRows()) ?? [] }
                }
            }
        }
        .opensMoviesAndPeople(service)
    }
}
