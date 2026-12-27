import Foundation

/// The clip that stands in for every movie and episode. `scripts/make-demo-movie.swift` draws it.
enum FakeMovie {
    static let seconds = 60

    static func url() throws -> URL {
        guard let url = Bundle.main.url(forResource: "demo", withExtension: "mp4") else { throw JellyfinError.cannotPlay }
        return url
    }
}
