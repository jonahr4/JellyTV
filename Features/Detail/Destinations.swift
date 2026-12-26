import SwiftUI

/// Everything in the library with one person in it.
struct PersonView: View {
    let person: CastMember
    let service: any JellyfinService

    var body: some View {
        LoadedView({ [service, person] in try await service.titles(with: person) }) { titles in
            VStack(alignment: .leading, spacing: 0) {
                Text(person.name).font(.title2).bold()
                TitleGrid(items: titles)
            }
        }
        .toolbar(.hidden, for: .tabBar)
    }
}

/// An episode opened from its own show, whose page is one step back.
struct EpisodeInShow: Hashable {
    let item: MediaItem
}

extension View {
    /// Lets cards inside a navigation stack open movies, shows, episodes, and people.
    func opensTitlesAndPeople(_ service: any JellyfinService) -> some View {
        navigationDestination(for: MediaItem.self) { item in
            if item.kind == .show {
                ShowDetailView(item: item, service: service)
            } else {
                MovieDetailView(item: item, service: service)
            }
        }
        .navigationDestination(for: EpisodeInShow.self) { MovieDetailView(item: $0.item, linksToShow: false, service: service) }
        .navigationDestination(for: CastMember.self) { PersonView(person: $0, service: service) }
    }
}
