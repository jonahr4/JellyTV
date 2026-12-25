import SwiftUI

/// Everything in the library with one person in it.
struct PersonView: View {
    let person: CastMember
    let service: any JellyfinService

    var body: some View {
        LoadedView({ [service, person] in try await service.movies(with: person) }) { movies in
            VStack(alignment: .leading, spacing: 0) {
                Text(person.name).font(.title2).bold()
                MovieGrid(items: movies)
            }
        }
        .toolbar(.hidden, for: .tabBar)
    }
}

extension View {
    /// Lets cards inside a navigation stack open movies and people.
    func opensMoviesAndPeople(_ service: any JellyfinService) -> some View {
        navigationDestination(for: MediaItem.self) { MovieDetailView(item: $0, service: service) }
            .navigationDestination(for: CastMember.self) { PersonView(person: $0, service: service) }
    }
}
