import SwiftUI

struct MoviesView: View {
    let service: any JellyfinService

    var body: some View {
        LoadedView({ try await service.movies() }) { movies in
            if movies.isEmpty {
                ContentUnavailableView(
                    "No Movies Yet", systemImage: "film", description: Text("Movies you add to Jellyfin appear here.")
                )
            } else {
                TitleGrid(items: movies)
            }
        }
        .opensTitlesAndPeople(service)
    }
}
