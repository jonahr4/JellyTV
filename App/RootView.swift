import SwiftUI

struct RootView: View {
    let service: any JellyfinService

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
        }
    }
}
