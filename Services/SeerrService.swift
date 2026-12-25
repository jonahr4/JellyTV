import Foundation

/// Talks to Seerr (also known as Jellyseerr).
///
/// Signing in needs no password. Seerr asks Jellyfin for a Quick Connect code, and the app approves it with the session
/// it already has. The sign-in lasts while the app is open and is made again when needed, so nothing is stored.
actor SeerrService: RequestService {
    private let server: URL
    private let session: URLSession
    private let approve: @Sendable (String) async throws -> Void
    private var signingIn: Task<Void, any Error>?
    private var isSignedIn = false

    /// `approve` accepts a Quick Connect code on Jellyfin.
    init(server: URL, configuration: URLSessionConfiguration = .server, approve: @escaping @Sendable (String) async throws -> Void) {
        self.server = server
        self.approve = approve
        // The configuration keeps cookies in memory only, apart from every other session.
        session = URLSession(configuration: configuration)
    }

    /// Checks the address and signs in, for the settings page.
    func connect() async throws {
        guard let info = try? await fetch(PublicSettings.self, "settings/public", signsIn: false) else {
            // Tells an address that answers with something else from one that doesn't answer.
            _ = try await send("status", signsIn: false)
            throw RequestError.notSeerr
        }
        // Seerr's number for having no media server.
        guard info.initialized, info.mediaServerType != 4 else { throw RequestError.notSetUp }
        try await signIn()
    }

    // MARK: Browsing

    func storeRows() async throws -> [StoreRow] {
        // The first row decides whether the page works. The others can be missing.
        let popular = try await page("discover/movies")
        let others: [(title: String, path: String)] = [
            ("Coming Soon", "discover/movies/upcoming"), ("Action", "discover/movies/genre/28"),
            ("Comedy", "discover/movies/genre/35"), ("Drama", "discover/movies/genre/18"),
            ("Science Fiction", "discover/movies/genre/878"), ("Horror", "discover/movies/genre/27"),
            ("Thriller", "discover/movies/genre/53"), ("Animation", "discover/movies/genre/16"),
            ("Family", "discover/movies/genre/10751"), ("Documentary", "discover/movies/genre/99"),
        ]
        let rows = await withTaskGroup(of: (Int, [StoreMovie]).self) { group in
            for (index, row) in others.enumerated() {
                group.addTask { (index, (try? await self.page(row.path)) ?? []) }
            }
            var rows: [Int: [StoreMovie]] = [:]
            for await (index, movies) in group { rows[index] = movies }
            return rows
        }
        return [StoreRow(title: "Popular", movies: popular)] + others.enumerated().compactMap { index, row in
            guard let movies = rows[index], !movies.isEmpty else { return nil }
            return StoreRow(title: row.title, movies: movies)
        }
    }

    func search(_ text: String) async throws -> [StoreMovie] {
        // Seerr rejects reserved characters that URLComponents leaves alone.
        let query = text.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
        return try await fetch(Page.self, "search?query=\(query)").results.compactMap { movie($0) }
    }

    func requests() async throws -> [StoreMovie] {
        let list = try await fetch(RequestList.self, "request?take=30&sort=added&filter=all&mediaType=movie").results
        // Requests only carry a number, so each movie is looked up for its name and poster.
        let found = await withTaskGroup(of: (Int, StoreMovie?).self) { group in
            for (index, entry) in list.enumerated() {
                guard let id = entry.media?.tmdbId else { continue }
                group.addTask {
                    var movie = try? await self.storeMovie(id)
                    if entry.status == 3 { movie?.status = .declined }
                    return (index, movie)
                }
            }
            var movies: [Int: StoreMovie] = [:]
            for await (index, movie) in group { movies[index] = movie }
            return movies
        }
        var seen = Set<Int>()
        return list.indices.compactMap { found[$0] }.filter { seen.insert($0.id).inserted }
    }

    func storeDetails(_ id: Int) async throws -> StoreDetails {
        async let profiles = profiles()
        let found = try await fetch(Movie.self, "movie/\(id)")
        guard let movie = movie(found) else { throw RequestError.notSeerr }
        return StoreDetails(
            movie: movie, runtimeMinutes: found.runtime.flatMap { $0 > 0 ? $0 : nil }, genres: (found.genres ?? []).map(\.name),
            score: found.voteAverage.flatMap { $0 > 0 ? $0 : nil }, cast: (found.credits?.cast ?? []).prefix(5).map(\.name),
            profiles: await profiles
        )
    }

    func request(_ id: Int, profile: QualityProfile?) async throws {
        var body: [String: any Sendable] = ["mediaType": "movie", "mediaId": id]
        if let profile {
            body["profileId"] = profile.id
            body["serverId"] = profile.serverID
        }
        _ = try await send("request", body: JSONSerialization.data(withJSONObject: body))
    }

    // MARK: Reading answers

    private func storeMovie(_ id: Int) async throws -> StoreMovie? {
        movie(try await fetch(Movie.self, "movie/\(id)"))
    }

    private func page(_ path: String) async throws -> [StoreMovie] {
        try await fetch(Page.self, path).results.compactMap { movie($0) }
    }

    private func profiles() async -> [QualityProfile] {
        guard let user = try? await fetch(User.self, "auth/me"), user.canChooseQuality,
              let servers = try? await fetch([MovieServer].self, "service/radarr"),
              let server = servers.first(where: { $0.isDefault == true && $0.is4k != true }) ?? servers.first,
              let details = try? await fetch(MovieServerDetails.self, "service/radarr/\(server.id)")
        else { return [] }
        return details.profiles.map { QualityProfile(id: $0.id, name: $0.name, serverID: server.id) }
    }

    /// Nil for shows and people, which searches also return.
    private func movie(_ found: Movie) -> StoreMovie? {
        guard found.mediaType == nil || found.mediaType == "movie", let title = found.title else { return nil }
        let status: StoreMovie.Status = switch found.mediaInfo?.status {
        case 2: .waitingForApproval
        case 3: .onItsWay
        case 4, 5: .available
        default: .notRequested
        }
        return StoreMovie(
            id: found.id, title: title, year: found.releaseDate.flatMap { Int($0.prefix(4)) }, overview: found.overview ?? "",
            poster: image(found.posterPath, "w500"), backdrop: image(found.backdropPath, "w1280"), status: status,
            libraryID: status == .available ? found.mediaInfo?.jellyfinMediaId : nil
        )
    }

    /// Through the server, so the Apple TV only ever talks to addresses someone typed in.
    private func image(_ path: String?, _ size: String) -> URL? {
        path.map { server.appending(path: "imageproxy/tmdb/t/p/\(size)\($0)") }
    }

    // MARK: Sending

    private func fetch<T: Decodable>(_ type: T.Type, _ path: String, signsIn: Bool = true) async throws -> T {
        let data = try await send(path, signsIn: signsIn)
        do { return try JSONDecoder().decode(type, from: data) } catch { throw RequestError.notSeerr }
    }

    private func send(_ path: String, body: Data? = nil, signsIn: Bool = true) async throws -> Data {
        if signsIn, !isSignedIn { try await signIn() }
        var (data, status) = try await answer(path, body: body)
        // The session ran out, or the server restarted.
        if signsIn, status == 401 {
            isSignedIn = false
            try await signIn()
            (data, status) = try await answer(path, body: body)
        }
        switch status {
        case 200..<300: return data
        case 401: throw RequestError.notAllowed
        case 403:
            let text = String(decoding: data, as: UTF8.self).lowercased()
            if text.contains("initial setup") { throw RequestError.notSetUp }
            throw text.contains("quota") ? RequestError.limitReached : .notAllowed
        case 409: throw RequestError.alreadyRequested
        case 500...: throw RequestError.offline
        default: throw RequestError.notSeerr
        }
    }

    private func answer(_ path: String, body: Data?) async throws -> (Data, Int) {
        guard let url = URL(string: server.absoluteString.trimmingSuffix("/") + "/api/v1/" + path) else { throw RequestError.notSeerr }
        var request = URLRequest(url: url)
        if let body {
            request.httpMethod = "POST"
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        do {
            let (data, response) = try await session.data(for: request)
            return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch {
            throw RequestError.offline
        }
    }

    /// Several rows load at once, so they share one sign-in.
    private func signIn() async throws {
        if let signingIn { return try await signingIn.value }
        let task = Task { try await quickConnect() }
        signingIn = task
        defer { signingIn = nil }
        try await task.value
        isSignedIn = true
    }

    private func quickConnect() async throws {
        let code = try await fetch(Code.self, from: "auth/jellyfin/quickconnect/initiate", body: Data("{}".utf8))
        do { try await approve(code.code) } catch is CancellationError { throw CancellationError() } catch { throw RequestError.notAllowed }
        let secret = try JSONSerialization.data(withJSONObject: ["secret": code.secret])
        _ = try await send("auth/jellyfin/quickconnect/authenticate", body: secret, signsIn: false)
    }

    private func fetch<T: Decodable>(_ type: T.Type, from path: String, body: Data) async throws -> T {
        let data = try await send(path, body: body, signsIn: false)
        do { return try JSONDecoder().decode(type, from: data) } catch { throw RequestError.notSeerr }
    }
}

private extension String {
    func trimmingSuffix(_ suffix: String) -> String {
        hasSuffix(suffix) ? String(dropLast(suffix.count)) : self
    }
}

// MARK: Seerr's answers

private struct PublicSettings: Decodable {
    let initialized: Bool
    let mediaServerType: Int?
}

private struct Code: Decodable {
    let code: String
    let secret: String
}

private struct Page: Decodable {
    let results: [Movie]
}

private struct Movie: Decodable {
    struct Info: Decodable {
        let status: Int?
        let jellyfinMediaId: String?
    }

    struct Named: Decodable {
        let name: String
    }

    struct Credits: Decodable {
        let cast: [Named]?
    }

    let id: Int
    let mediaType: String?
    let title: String?
    let overview: String?
    let releaseDate: String?
    let posterPath: String?
    let backdropPath: String?
    let voteAverage: Double?
    let runtime: Int?
    let genres: [Named]?
    let credits: Credits?
    let mediaInfo: Info?
}

private struct RequestList: Decodable {
    struct Entry: Decodable {
        struct Media: Decodable {
            let tmdbId: Int?
        }

        let status: Int?
        let media: Media?
    }

    let results: [Entry]
}

private struct User: Decodable {
    let permissions: Int?

    /// Seerr's flags for administrators and for choosing advanced options.
    var canChooseQuality: Bool { (permissions ?? 0) & (2 | 8192) != 0 }
}

private struct MovieServer: Decodable {
    let id: Int
    let isDefault: Bool?
    let is4k: Bool?
}

private struct MovieServerDetails: Decodable {
    struct Profile: Decodable {
        let id: Int
        let name: String
    }

    let profiles: [Profile]
}
