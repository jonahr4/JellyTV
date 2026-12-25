@preconcurrency import AVFoundation
import Synchronization

/// Corrects subtitle timing by handing the player edited copies of Jellyfin's playlists.
///
/// Jellyfin tells the player that every stream starts at 10 seconds. That is true for its older format, but the
/// streams this app uses start at 0, so subtitles would show 10 seconds late. The player needs that mark and won't take
/// subtitle text from an app, so the playlist asks the server to count from 10 seconds in instead, which cancels it out.
/// Lines that end in the first 10 seconds are lost. Video, audio, and subtitle text still come straight from the server.
final class StreamPlaylists: NSObject, AVAssetResourceLoaderDelegate, Sendable {
    /// A scheme the player doesn't know makes it ask this class instead.
    private static let prefix = "jellytv-"
    private let session: URLSession
    /// Where each subtitle track's playlist is, in the order the player lists them.
    private let subtitlePlaylists = Mutex<[URL]>([])

    init(session: URLSession = .shared) {
        self.session = session
    }

    /// Keep this object for as long as the asset is in use. The asset doesn't.
    func asset(for url: URL) -> AVURLAsset {
        let asset = AVURLAsset(url: Self.routed(url))
        asset.resourceLoader.setDelegate(self, queue: .main)
        return asset
    }

    func resourceLoader(
        _ resourceLoader: AVAssetResourceLoader, shouldWaitForLoadingOfRequestedResource request: AVAssetResourceLoadingRequest
    ) -> Bool {
        guard let routed = request.request.url, let url = Self.original(routed) else { return false }
        nonisolated(unsafe) let request = request
        Task { @MainActor in
            do {
                let (data, response) = try await session.data(from: url)
                guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
                guard !request.isCancelled else { return }
                let text = String(decoding: data, as: UTF8.self)
                let tracks = Self.subtitlePlaylists(in: text, from: url)
                if !tracks.isEmpty { self.subtitlePlaylists.withLock { $0 = tracks } }
                let edited = Data(Self.edited(text, from: url).utf8)
                request.contentInformationRequest?.contentType = "public.m3u-playlist"
                request.contentInformationRequest?.contentLength = Int64(edited.count)
                if let wanted = request.dataRequest {
                    let rest = edited.dropFirst(Int(wanted.requestedOffset))
                    wanted.respond(with: Data(wanted.requestsAllDataToEndOfResource ? rest : rest.prefix(wanted.requestedLength)))
                }
                request.finishLoading()
            } catch {
                if !request.isCancelled { request.finishLoading(with: error) }
            }
        }
        return true
    }

    /// Waits until the server can hand over a track's text right away.
    ///
    /// The first time, Jellyfin reads the whole movie to pull out its subtitles, which can take over a minute. The
    /// player would hold the movie back for that.
    func prepareSubtitles(_ index: Int) async {
        let tracks = subtitlePlaylists.withLock { $0 }
        guard tracks.indices.contains(index), let (data, _) = try? await session.data(from: tracks[index]) else { return }
        let playlist = Self.edited(String(decoding: data, as: UTF8.self), from: tracks[index])
        guard let piece = playlist.split(separator: "\n").first(where: { !$0.hasPrefix("#") }),
              let url = URL(string: String(piece)) else { return }
        _ = try? await session.data(for: URLRequest(url: url, timeoutInterval: 600))
    }

    static func subtitlePlaylists(in playlist: String, from url: URL) -> [URL] {
        playlist.split(separator: "\n").filter { $0.hasPrefix("#EXT-X-MEDIA:") && $0.contains("TYPE=SUBTITLES") }.compactMap {
            $0.firstMatch(of: /URI="([^"]+)"/).map { complete(String($0.1), from: url) }
        }
    }

    static func edited(_ playlist: String, from url: URL) -> String {
        subtitles(playlist, from: url) ?? main(playlist, from: url)
    }

    /// One piece for the whole movie, because the server can only count from where a piece starts.
    private static func subtitles(_ playlist: String, from url: URL) -> String? {
        let lines = playlist.split(whereSeparator: \.isNewline)
        guard let first = lines.first(where: { !$0.hasPrefix("#") }), first.contains("stream.vtt"),
              var parts = URLComponents(url: complete(String(first), from: url), resolvingAgainstBaseURL: false)
        else { return nil }
        let changed = ["copytimestamps", "addvtttimemap", "startpositionticks", "endpositionticks"]
        parts.percentEncodedQueryItems = (parts.percentEncodedQueryItems ?? []).filter { !changed.contains($0.name.lowercased()) } + [
            URLQueryItem(name: "CopyTimestamps", value: "false"),
            URLQueryItem(name: "AddVttTimeMap", value: "true"),
            URLQueryItem(name: "StartPositionTicks", value: "100000000"),
        ]
        guard let piece = parts.url else { return nil }
        let seconds = lines.compactMap { $0.firstMatch(of: /^#EXTINF:([0-9.]+)/).flatMap { Double($0.1) } }.reduce(0, +)
        return """
        #EXTM3U
        #EXT-X-TARGETDURATION:\(Int(seconds.rounded(.up)))
        #EXT-X-VERSION:3
        #EXT-X-MEDIA-SEQUENCE:0
        #EXT-X-PLAYLIST-TYPE:VOD
        #EXTINF:\(seconds),
        \(piece.absoluteString)
        #EXT-X-ENDLIST

        """
    }

    /// Makes every address complete and sends subtitle playlists back through here.
    private static func main(_ playlist: String, from url: URL) -> String {
        playlist.split(separator: "\n", omittingEmptySubsequences: false).map { line in
            guard line.hasPrefix("#") else {
                let address = line.trimmingCharacters(in: .whitespaces)
                return address.isEmpty ? "" : complete(address, from: url).absoluteString
            }
            return String(line).replacing(/URI="([^"]+)"/) { match in
                let address = complete(String(match.1), from: url)
                let isSubtitles = line.hasPrefix("#EXT-X-MEDIA:") && line.contains("TYPE=SUBTITLES")
                return "URI=\"\((isSubtitles ? routed(address) : address).absoluteString)\""
            }
        }.joined(separator: "\n")
    }

    private static func complete(_ address: String, from url: URL) -> URL {
        URL(string: address, relativeTo: url)?.absoluteURL ?? url
    }

    static func routed(_ url: URL) -> URL {
        URL(string: prefix + url.absoluteString) ?? url
    }

    static func original(_ url: URL) -> URL? {
        guard url.absoluteString.hasPrefix(prefix) else { return nil }
        return URL(string: String(url.absoluteString.dropFirst(prefix.count)))
    }
}
