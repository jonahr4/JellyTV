import SwiftUI

struct MoviesView: View {
    let service: any JellyfinService

    var body: some View {
        LoadedView({ try await service.movies() }) { MovieGrid(items: $0) }
            .navigationDestination(for: MediaItem.self) { MovieDetailView(item: $0, service: service) }
    }
}

struct MovieGrid: View {
    let items: [MediaItem]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: 48)], spacing: 56) {
                ForEach(items) { MediaCard(item: $0) }
            }
            .padding(.vertical, 28)
        }
        .scrollClipDisabled()
    }
}
