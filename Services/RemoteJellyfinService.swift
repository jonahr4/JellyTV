import Foundation
import Get
import JellyfinAPI

/// Talks to a real server. SDK types stay inside this folder.
struct RemoteJellyfinService: JellyfinService {
    static let oldestSupportedVersion = "12.1"

    let client: JellyfinClient
    let url: URL
    let userID: String?
    let deviceID: String
    private let onSessionEnded: @Sendable () -> Void

    /// `onSessionEnded` runs when the server stops accepting the token.
    init(
        url: URL,
        deviceID: String,
        user: Session? = nil,
        session: URLSessionConfiguration = .server,
        onSessionEnded: @escaping @Sendable () -> Void = {}
    ) {
        self.url = url
        userID = user?.userID
        self.deviceID = deviceID
        self.onSessionEnded = onSessionEnded
        client = JellyfinClient(
            configuration: .init(
                url: url,
                accessToken: user?.accessToken,
                client: "NightFin",
                deviceName: "Apple TV",
                deviceID: deviceID,
                version: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
            ),
            sessionConfiguration: session
        )
    }

    func server() async throws -> ServerInfo {
        let info = try await send(Paths.getPublicSystemInfo)
        guard info.productName?.contains("Jellyfin") == true, let version = info.version else {
            throw JellyfinError.notJellyfin
        }
        guard version.compare(Self.oldestSupportedVersion, options: .numeric) != .orderedAscending else {
            throw JellyfinError.unsupportedVersion(version)
        }
        return ServerInfo(name: info.serverName ?? "Jellyfin", version: version)
    }

    func startQuickConnect() async throws -> QuickConnectRequest {
        let result = try await send(Paths.initiateQuickConnect, errors: [401: .quickConnectOff])
        guard let code = result.code, let secret = result.secret else { throw JellyfinError.notJellyfin }
        return QuickConnectRequest(code: code, secret: secret)
    }

    func finishQuickConnect(_ request: QuickConnectRequest) async throws -> Session? {
        let state = try await send(Paths.getQuickConnectState(secret: request.secret), errors: [404: .codeExpired])
        guard state.isAuthenticated == true else { return nil }
        return try session(
            from: await send(
                Paths.authenticateWithQuickConnect(.init(secret: request.secret)), errors: [401: .codeExpired]
            )
        )
    }

    func signIn(username: String, password: String) async throws -> Session {
        try session(
            from: await send(
                Paths.authenticateUserByName(.init(pw: password, username: username)), errors: [401: .wrongPassword]
            )
        )
    }

    func userName() async throws -> String {
        try await send(Paths.getCurrentUser).name ?? ""
    }

    /// The SDK's own sign-out needs an administrator, so this uses the regular one.
    func signOut() async throws {
        try await perform { _ = try await client.send(Paths.reportSessionEnded) }
    }

    func home() async throws -> HomeContent {
        async let resume = send(Paths.getResumeItems(parameters: .init(
            userID: userID, limit: 20, fields: [.overview], mediaTypes: [.video], includeItemTypes: [.movie, .episode]
        )))
        async let latest = send(Paths.getLatestMedia(parameters: .init(
            userID: userID, fields: [.overview], includeItemTypes: [.movie], limit: 20
        )))
        async let nextUp = nextUp()
        async let newShows = items {
            $0.includeItemTypes = [.series]
            $0.sortBy = [.dateLastContentAdded]
            $0.sortOrder = [.descending]
            $0.limit = 20
        }
        // Home still works for movies when the show rows can't load.
        return try await HomeContent(
            continueWatching: (resume.items ?? []).compactMap { MediaItem($0, server: url) },
            nextUp: (try? nextUp) ?? [],
            recentlyAdded: latest.compactMap { MediaItem($0, server: url) },
            newShows: ((try? newShows) ?? []).compactMap { MediaItem($0, server: url) }
        )
    }

    func homeRows() async throws -> [HomeRow] {
        async let recommended = send(Paths.getMovieRecommendations(parameters: .init(
            userID: userID, fields: [.overview], categoryLimit: 6, itemLimit: HomeRows.largestRow
        )))
        async let library = items {
            $0.includeItemTypes = [.movie, .series]
            $0.fields = [.overview, .genres]
        }
        // Genres still work when the server can't recommend anything.
        let suggestions = ((try? await recommended) ?? []).compactMap { row -> HomeRow? in
            guard let title = row.title else { return nil }
            return HomeRow(title: title, kind: .suggestion, items: (row.items ?? []).compactMap { MediaItem($0, server: url) })
        }
        let movies = try await library.compactMap { movie in
            MediaItem(movie, server: url).map { item in
                LibraryMovie(
                    item: item, genres: movie.genres ?? [],
                    isWatched: item.isWatched || item.progress != nil || (movie.userData?.playedPercentage ?? 0) > 0,
                    rating: Double(movie.communityRating ?? 0)
                )
            }
        }
        return HomeRows.build(suggestions: suggestions, movies: movies)
    }

    func movies() async throws -> [MediaItem] {
        try await movies { _ in }
    }

    func titles(with person: CastMember) async throws -> [MediaItem] {
        try await movies {
            $0.includeItemTypes = [.movie, .series]
            $0.personIDs = [person.id]
        }
    }

    func related(to item: MediaItem) async throws -> [MediaItem] {
        let result = try await send(Paths.getSimilarItems(
            itemID: item.id, parameters: .init(userID: userID, limit: 20, fields: [.overview])
        ))
        return (result.items ?? []).compactMap { MediaItem($0, server: url) }.filter { $0.kind == item.kind }
    }

    private func movies(_ narrow: (inout Paths.GetItemsParameters) -> Void) async throws -> [MediaItem] {
        try await items(narrow).compactMap { MediaItem($0, server: url) }
    }

    func items(_ narrow: (inout Paths.GetItemsParameters) -> Void) async throws -> [BaseItemDto] {
        var query = Paths.GetItemsParameters()
        query.userID = userID
        query.isRecursive = true
        query.includeItemTypes = [.movie]
        query.sortBy = [.sortName]
        query.sortOrder = [.ascending]
        query.fields = [.overview]
        // Lists each movie, even when the server groups them into collections.
        query.isCollapseBoxSetItems = false
        narrow(&query)
        return try await send(Paths.getItems(parameters: query)).items ?? []
    }

    private func session(from result: AuthenticationResult) throws -> Session {
        guard let token = result.accessToken, let userID = result.user?.id else { throw JellyfinError.notJellyfin }
        return Session(server: url, userID: userID, accessToken: token)
    }

    /// `errors` gives a status code a meaning specific to this request.
    func send<T: Decodable & Sendable>(
        _ request: Request<T>, errors: [Int: JellyfinError] = [:]
    ) async throws -> T {
        try await perform(errors: errors) { try await client.send(request).value }
    }

    func perform<T>(errors: [Int: JellyfinError] = [:], _ work: () async throws -> T) async throws -> T {
        do {
            return try await work()
        } catch APIError.unacceptableStatusCode(let status) where errors[status] != nil {
            throw errors[status]!
        } catch APIError.unacceptableStatusCode(401) where client.accessToken != nil {
            onSessionEnded()
            throw JellyfinError.notSignedIn
        } catch {
            throw Self.translate(error)
        }
    }

    private static func translate(_ error: any Error) -> any Error {
        switch error {
        case is CancellationError:
            return error
        case let error as URLError:
            switch error.code {
            case .cancelled: return CancellationError()
            case .badServerResponse, .cannotParseResponse, .httpTooManyRedirects: return JellyfinError.notJellyfin
            default: return JellyfinError.offline
            }
        case APIError.unacceptableStatusCode(500...):
            // Jellyfin answers 503 while it starts.
            return JellyfinError.offline
        default:
            return JellyfinError.notJellyfin
        }
    }
}

private extension RecommendationDto {
    var title: String? {
        guard let name = baselineItemName, !name.isEmpty else { return nil }
        return switch recommendationType {
        case .similarToRecentlyPlayed: "Because You Watched \(name)"
        case .similarToLikedItem: "Because You Like \(name)"
        case .hasDirectorFromRecentlyPlayed, .hasLikedDirector: "Directed by \(name)"
        case .hasActorFromRecentlyPlayed, .hasLikedActor: "Starring \(name)"
        case nil: nil
        }
    }
}

extension URLSessionConfiguration {
    /// Fails sooner than the default 60 seconds and keeps nothing on disk.
    static var server: URLSessionConfiguration {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 10
        return configuration
    }
}
