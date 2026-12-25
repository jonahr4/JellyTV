import SwiftUI

/// Movies to request, laid out like a store.
struct StoreView: View {
    let store: any RequestService
    let service: any JellyfinService
    @State private var requests: [StoreMovie] = []

    var body: some View {
        LoadedView({ [store] in try await store.storeRows() }) { rows in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 32) {
                    NavigationLink(value: StoreSearch()) { Label("Search for Movies", systemImage: "magnifyingglass") }
                        // As wide as the page, so moving down from any tab lands here.
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .focusSection()
                    if let first = rows.first { StoreRowView(title: first.title, movies: first.movies, isWide: true) }
                    if !requests.isEmpty { StoreRowView(title: "Requested", movies: requests) }
                    ForEach(rows.dropFirst()) { StoreRowView(title: $0.title, movies: $0.movies) }
                }
            }
            .scrollClipDisabled()
        } failure: { StoreFailure(error: $0) }
        // Again on every visit, so a new request shows up.
        .onAppear { Task { if let found = try? await store.requests() { requests = found } } }
        .navigationDestination(for: StoreMovie.self) { StoreMovieView(movie: $0, store: store, service: service) }
        .navigationDestination(for: StoreSearch.self) { _ in StoreSearchView(store: store) }
        .opensMoviesAndPeople(service)
    }
}

struct StoreSearch: Hashable {}

private struct StoreFailure: View {
    let error: any Error

    var body: some View {
        Label("Can't Reach Seerr", systemImage: "wifi.exclamationmark")
        Text(SeerrMessage.text(for: error)).font(.callout).foregroundStyle(.secondary)
    }
}

enum SeerrMessage {
    static func text(for error: any Error) -> String {
        switch error {
        case RequestError.notSeerr: "Something answered, but it isn't Seerr."
        case RequestError.notSetUp: "Seerr isn't linked to Jellyfin yet. Finish its setup in a web browser, then try again."
        case RequestError.notAllowed: "Your Jellyfin account isn't allowed to do this in Seerr."
        case RequestError.alreadyRequested: "This was already requested."
        case RequestError.limitReached: "You've reached your request limit."
        default: "Check the address in Settings and that Seerr is running."
        }
    }
}

struct StoreRowView: View {
    let title: String
    let movies: [StoreMovie]
    /// Shows stills instead of posters, for the row at the top.
    var isWide = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.headline)
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: 48) {
                    ForEach(movies) { StoreCard(movie: $0, shape: isWide ? .wide : .poster) }
                }
                .padding(.vertical, 28)
            }
            .scrollClipDisabled()
        }
        .focusSection()
    }
}

struct StoreCard: View {
    let movie: StoreMovie
    var shape = Artwork.Shape.poster

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            NavigationLink(value: movie) {
                StoreArtwork(movie: movie, shape: shape)
                    .overlay(alignment: .topTrailing) {
                        if let icon = movie.status.icon {
                            Image(systemName: icon)
                                .font(.callout)
                                .foregroundStyle(.white, .black.opacity(0.6))
                                .padding(14)
                        }
                    }
            }
            .buttonStyle(.card)
            .accessibilityLabel(movie.title)
            .accessibilityValue(movie.status.name ?? "")

            VStack(alignment: .leading, spacing: 2) {
                Text(movie.title).font(.caption).lineLimit(1)
                Text(movie.status.name ?? movie.year.map(String.init) ?? " ").font(.caption2).foregroundStyle(.secondary)
            }
            .frame(width: shape.size.width, alignment: .leading)
            .accessibilityHidden(true)
        }
    }
}

struct StoreArtwork: View {
    let movie: StoreMovie
    let shape: Artwork.Shape

    var body: some View {
        // Drawn artwork stands in for anything without a picture.
        let item = MediaItem(id: String(movie.id), title: movie.title, year: movie.year, runtimeMinutes: nil, overview: "")
        Group {
            if let url = shape == .poster ? movie.poster : movie.backdrop {
                ServerImage(url: url) { Artwork(item: item, shape: shape) }
            } else {
                Artwork(item: item, shape: shape)
            }
        }
        .frame(width: shape.size.width, height: shape.size.height)
        .clipped()
    }
}

extension StoreMovie.Status {
    var name: String? {
        switch self {
        case .notRequested: nil
        case .waitingForApproval: "Waiting for Approval"
        case .onItsWay: "On Its Way"
        case .available: "In Your Library"
        case .declined: "Declined"
        }
    }

    var icon: String? {
        switch self {
        case .notRequested: nil
        case .waitingForApproval: "clock.circle.fill"
        case .onItsWay: "arrow.down.circle.fill"
        case .available: "checkmark.circle.fill"
        case .declined: "xmark.circle.fill"
        }
    }
}
