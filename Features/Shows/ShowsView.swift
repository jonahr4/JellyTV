import SwiftUI

struct ShowsView: View {
    let service: any JellyfinService

    var body: some View {
        LoadedView({ try await service.shows() }) { shows in
            if shows.isEmpty {
                ContentUnavailableView(
                    "No Shows Yet", systemImage: "tv", description: Text("Shows you add to Jellyfin appear here.")
                )
            } else {
                TitleGrid(items: shows)
            }
        }
        .opensTitlesAndPeople(service)
    }
}
