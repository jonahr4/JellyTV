import Foundation

/// One picture on the server, before anyone knows how big it will be shown.
struct ItemImage: Hashable, Sendable {
    /// Jellyfin serves artwork without a token, so this is safe to keep in a cache.
    let url: URL

    /// Asks the server for a picture that just covers this many pixels.
    func filling(width: Int, height: Int) -> URL {
        url.appending(queryItems: [
            URLQueryItem(name: "fillWidth", value: String(width)),
            URLQueryItem(name: "fillHeight", value: String(height)),
            URLQueryItem(name: "quality", value: "90"),
        ])
    }
}
