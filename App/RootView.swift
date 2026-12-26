import SwiftUI

struct RootView: View {
    let service: any JellyfinService
    let signOut: () async -> Void

    var body: some View {
        TabView {
            Tab("Home", systemImage: "house") {
                NavigationStack { HomeView(service: service) }
            }
            Tab("Movies", systemImage: "film") {
                NavigationStack { MoviesView(service: service) }
            }
            Tab("Shows", systemImage: "play.tv") {
                NavigationStack { ShowsView(service: service) }
            }
            Tab("Search", systemImage: "magnifyingglass", role: .search) {
                NavigationStack { SearchView(service: service) }
            }
            Tab("Settings", systemImage: "gearshape") {
                NavigationStack { SettingsView(service: service, signOut: signOut) }
            }
        }
    }
}
