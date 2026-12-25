import SwiftUI

struct SearchView: View {
    let service: any JellyfinService
    @State private var query = ""

    var body: some View {
        LoadedView({ try await service.movies() }) { movies in
            let matches = Self.matches(for: query, in: movies)
            if matches.isEmpty, !query.isEmpty {
                ContentUnavailableView.search(text: query)
            } else {
                MovieGrid(items: matches)
            }
        }
        .searchable(text: $query, prompt: "Movies")
        .navigationDestination(for: MediaItem.self) { MovieDetailView(item: $0, service: service) }
    }

    nonisolated static func matches(for query: String, in movies: [MediaItem]) -> [MediaItem] {
        let query = query.trimmingCharacters(in: .whitespaces)
        return query.isEmpty ? movies : movies.filter { $0.title.localizedStandardContains(query) }
    }
}
