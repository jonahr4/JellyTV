import Foundation
import Synchronization

/// Made-up movies to request, so the store can be tried without a server.
struct FakeRequestService: RequestService {
    /// Requests made while the app is open.
    private static let made = Mutex<[Int: StoreMovie.Status]>([:])

    func connect() async throws {}

    func storeRows() async throws -> [StoreRow] {
        let movies = Self.movies.map(Self.updated)
        return ["Popular", "Coming Soon", "Action", "Comedy", "Drama"].enumerated().map { index, title in
            StoreRow(title: title, movies: Array(movies[index...] + movies[..<index]))
        }
    }

    func search(_ text: String) async throws -> [StoreMovie] {
        Self.movies.map(Self.updated).filter { $0.title.localizedStandardContains(text) }
    }

    func requests() async throws -> [StoreMovie] {
        Self.movies.map(Self.updated).filter { $0.status != .notRequested }
    }

    func storeDetails(_ id: Int) async throws -> StoreDetails {
        guard let movie = Self.movies.first(where: { $0.id == id }) else { throw RequestError.notSeerr }
        return StoreDetails(
            movie: Self.updated(movie), runtimeMinutes: 112, genres: ["Drama", "Adventure"], score: 7.4,
            cast: ["Ada Fenwick", "Tomas Reyl", "Ines Okafor"],
            profiles: [QualityProfile(id: 1, name: "HD-1080p", serverID: 0), QualityProfile(id: 2, name: "Ultra-HD", serverID: 0)]
        )
    }

    func request(_ id: Int, profile: QualityProfile?) async throws {
        Self.made.withLock { $0[id] = .onItsWay }
    }

    private static func updated(_ movie: StoreMovie) -> StoreMovie {
        var movie = movie
        movie.status = made.withLock { $0[movie.id] } ?? movie.status
        return movie
    }

    private static let movies = [
        ("The Glass Orchard", 2026), ("Second Winter", 2025), ("Halfway to Anywhere", 2024), ("The Cartographer's Son", 2026),
        ("Blue Hour", 2023), ("A Door in the Sea", 2022), ("Paper Kingdom", 2025), ("Low Tide", 2021),
    ].enumerated().map { index, movie in
        StoreMovie(
            id: index + 1, title: movie.0, year: movie.1, overview: "A quiet story that turns into something much larger.",
            status: index == 1 ? .onItsWay : .notRequested
        )
    }
}
