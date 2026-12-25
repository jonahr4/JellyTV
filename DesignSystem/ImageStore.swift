import UIKit

/// Downloads artwork once and keeps it ready to draw.
///
/// Addresses carry Jellyfin's tag for the picture, which changes when the picture does. A saved copy never goes stale.
final class ImageStore: Sendable {
    static let shared = ImageStore()

    /// NSCache is safe to use from any thread.
    private nonisolated(unsafe) let memory = NSCache<NSURL, UIImage>()
    private let session: URLSession

    init(configuration: URLSessionConfiguration = .artwork) {
        session = URLSession(configuration: configuration)
        memory.totalCostLimit = 200_000_000
    }

    /// Right away, so artwork that was already shown doesn't flash when it scrolls back.
    func cached(_ url: URL) -> UIImage? {
        memory.object(forKey: url as NSURL)
    }

    /// Nil when the server has no picture or can't be reached.
    func image(_ url: URL) async -> UIImage? {
        if let image = cached(url) { return image }
        guard let (data, response) = try? await session.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200,
              // Decoding here keeps scrolling smooth.
              let image = await UIImage(data: data)?.byPreparingForDisplay()
        else { return nil }
        let pixels = image.size.width * image.scale * image.size.height * image.scale
        memory.setObject(image, forKey: url as NSURL, cost: Int(pixels) * 4)
        return image
    }
}

extension URLSessionConfiguration {
    static var artwork: URLSessionConfiguration {
        let configuration = URLSessionConfiguration.default
        configuration.urlCache = URLCache(memoryCapacity: 0, diskCapacity: 300_000_000)
        configuration.requestCachePolicy = .returnCacheDataElseLoad
        configuration.timeoutIntervalForRequest = 15
        return configuration
    }
}
