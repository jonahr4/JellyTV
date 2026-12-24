import Foundation
import Get
import JellyfinAPI

extension RemoteJellyfinService {
    func playback(for itemID: String) async throws -> PlaybackSource {
        let response = try await send(Paths.getPostedPlaybackInfo(itemID: itemID, PlaybackInfoDto(
            deviceProfile: AppleTVProfile.device,
            enableDirectPlay: true,
            enableDirectStream: true,
            enableTranscoding: true,
            maxStreamingBitrate: AppleTVProfile.maxBitrate,
            // Off to start. A default picture subtitle would otherwise force a re-encode.
            subtitleStreamIndex: -1,
            userID: userID
        )))
        guard response.errorCode == nil,
              let media = response.mediaSources?.first(where: { $0.isSupportsDirectPlay == true })
              ?? response.mediaSources?.first(where: { $0.transcodingURL != nil }),
              let sourceID = media.id
        else { throw JellyfinError.cannotPlay }

        if media.isSupportsDirectPlay == true {
            return PlaybackSource(
                itemID: itemID, sourceID: sourceID, sessionID: response.playSessionID,
                url: directURL(itemID: itemID, media: media, sessionID: response.playSessionID), method: .directPlay
            )
        }
        guard let path = media.transcodingURL, let url = client.url(path: path) else { throw JellyfinError.cannotPlay }
        let reasons = Self.reasons(in: url)
        return PlaybackSource(
            itemID: itemID, sourceID: sourceID, sessionID: response.playSessionID, url: url,
            method: reasons.allSatisfy(Self.keepsVideo) ? .repackaged : .transcoded, reasons: reasons
        )
    }

    func endJob(for source: PlaybackSource) async throws {
        guard source.method != .directPlay, let sessionID = source.sessionID else { return }
        // The SDK leaves this call out.
        let request = Request<Void>(
            path: "/Videos/ActiveEncodings", method: .delete,
            query: [("deviceId", deviceID), ("playSessionId", sessionID)]
        )
        try await perform { _ = try await client.send(request) }
    }

    /// AVPlayer picks a file reader from the extension, and can't send the usual sign-in header.
    private func directURL(itemID: String, media: MediaSourceInfo, sessionID: String?) -> URL {
        let known = AppleTVProfile.containers.split(separator: ",").map(String.init)
        // Jellyfin can list several names for one container, such as "mov,mp4,m4a".
        let container = media.container?.split(separator: ",").map(String.init).first(where: known.contains) ?? "mp4"
        return url
            .appending(path: "Videos/\(itemID)/stream.\(container)")
            .appending(queryItems: [
                URLQueryItem(name: "static", value: "true"),
                URLQueryItem(name: "mediaSourceId", value: media.id),
                URLQueryItem(name: "playSessionId", value: sessionID),
                URLQueryItem(name: "ApiKey", value: client.accessToken),
            ].filter { $0.value != nil })
    }

    static func reasons(in url: URL) -> [String] {
        URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?
            .first { $0.name.lowercased() == "transcodereasons" }?.value?
            .split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) } ?? []
    }

    /// Container, tag, and audio problems are fixed without touching the picture.
    private static func keepsVideo(_ reason: String) -> Bool {
        reason.hasPrefix("Audio") || ["ContainerNotSupported", "VideoCodecTagNotSupported", "SecondaryAudioNotSupported"].contains(reason)
    }
}
