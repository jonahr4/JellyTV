import SwiftUI

struct HomeView: View {
    let service: any JellyfinService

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
                    VStack(alignment: .leading, spacing: 32) {
                        if !home.continueWatching.isEmpty {
                            MediaRow(title: "Continue Watching", items: home.continueWatching, shape: .wide)
                        }
                        if !home.recentlyAdded.isEmpty {
                            MediaRow(title: "Recently Added", items: home.recentlyAdded)
                        }
                    }
                }
                .scrollClipDisabled()
            }
        }
        .navigationDestination(for: MediaItem.self) { MovieDetailView(item: $0, service: service) }
    }
}
