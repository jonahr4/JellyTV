import SwiftUI

struct SearchView: View {
    let service: any JellyfinService
    @State private var query = ""

    var body: some View {
        LoadedView({ try await Self.everything(service) }) { titles in
            let matches = Self.matches(for: query, in: titles)
            if matches.isEmpty, !query.isEmpty {
                ContentUnavailableView.search(text: query)
            } else {
                TitleGrid(items: matches)
            }
        }
        .searchable(text: $query, prompt: "Movies and Shows")
        .opensTitlesAndPeople(service)
    }

    private nonisolated static func everything(_ service: any JellyfinService) async throws -> [MediaItem] {
        async let movies = service.movies()
        async let shows = service.shows()
        return try await (movies + shows).sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }

    nonisolated static func matches(for query: String, in titles: [MediaItem]) -> [MediaItem] {
        let query = query.trimmingCharacters(in: .whitespaces)
        return query.isEmpty ? titles : titles.filter { $0.title.localizedStandardContains(query) }
    }
}
