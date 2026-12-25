import Foundation

/// Finding and requesting movies that aren't in the library. Optional, and separate from Jellyfin.
protocol RequestService: Sendable {
    /// Checks the address and signs in.
    func connect() async throws
    /// Rows for browsing, like a store's front page.
    func storeRows() async throws -> [StoreRow]
    func search(_ text: String) async throws -> [StoreMovie]
    /// What has been requested, newest first.
    func requests() async throws -> [StoreMovie]
    func storeDetails(_ id: Int) async throws -> StoreDetails
    /// Nil uses the server's own quality profile.
    func request(_ id: Int, profile: QualityProfile?) async throws
}

struct StoreMovie: Identifiable, Hashable, Sendable {
    enum Status: Hashable, Sendable {
        case notRequested, waitingForApproval, onItsWay, available, declined
    }

    /// The Movie Database's number for it.
    let id: Int
    let title: String
    var year: Int?
    var overview = ""
    var poster: URL?
    var backdrop: URL?
    var status = Status.notRequested
    /// Set once it is in the library.
    var libraryID: String?
}

struct StoreRow: Identifiable, Sendable {
    let title: String
    let movies: [StoreMovie]
    var id: String { title }
}

struct StoreDetails: Sendable {
    var movie: StoreMovie
    var runtimeMinutes: Int?
    var genres: [String] = []
    /// Out of 10.
    var score: Double?
    var cast: [String] = []
    /// Empty when the server won't let this person choose.
    var profiles: [QualityProfile] = []
}

/// How good a copy to look for, such as "Ultra-HD". Set up by whoever runs the server.
struct QualityProfile: Identifiable, Hashable, Sendable {
    let id: Int
    let name: String
    let serverID: Int
}

enum RequestError: Error, Equatable {
    case offline
    /// Something answered, but it isn't Seerr.
    case notSeerr
    /// Seerr hasn't been linked to Jellyfin yet.
    case notSetUp
    /// Signed in, but this person can't use it, or can't request.
    case notAllowed
    case alreadyRequested
    case limitReached
}
