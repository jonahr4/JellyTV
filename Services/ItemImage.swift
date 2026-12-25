import Foundation

/// One picture on the server, before anyone knows how big it will be shown.
struct ItemImage: Hashable, Sendable {
    /// Jellyfin serves artwork without a token, so this is safe to keep in a cache.
    let url: URL

    /// Asks the server for a picture that just covers this many pixels.
    func filling(width: Int, height: Int) -> URL {
        sized("fillWidth", width, "fillHeight", height)
    }

    /// Asks for a picture no bigger than this many pixels, with nothing cut off.
    func fitting(width: Int, height: Int) -> URL {
        sized("maxWidth", width, "maxHeight", height)
    }

    private func sized(_ widthName: String, _ width: Int, _ heightName: String, _ height: Int) -> URL {
        url.appending(queryItems: [
            URLQueryItem(name: widthName, value: String(width)),
            URLQueryItem(name: heightName, value: String(height)),
            URLQueryItem(name: "quality", value: "90"),
        ])
    }
}
