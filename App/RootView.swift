import SwiftUI

struct RootView: View {
    let service: any JellyfinService
    let signOut: () async -> Void
    @Environment(AppSettings.self) private var settings

    var body: some View {
        TabView {
            Tab("Home", systemImage: "house") {
                NavigationStack { HomeView(service: service) }
            }
            Tab("Movies", systemImage: "film") {
                NavigationStack { MoviesView(service: service) }
            }
            Tab("Search", systemImage: "magnifyingglass", role: .search) {
                NavigationStack { SearchView(service: service) }
            }
            if let server = settings.requestsServer {
                Tab("Requests", systemImage: "plus.rectangle.on.folder") {
                    NavigationStack { StoreView(store: service.requestService(at: server), service: service) }
                }
            }
            Tab("Settings", systemImage: "gearshape") {
                NavigationStack { SettingsView(service: service, signOut: signOut) }
            }
        }
    }
}
