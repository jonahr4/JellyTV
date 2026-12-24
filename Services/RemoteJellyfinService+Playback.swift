import Foundation
import Get
import JellyfinAPI

extension RemoteJellyfinService {
    func playback(for itemID: String, audioTrackID: Int?) async throws -> PlaybackSource {
        let response = try await playbackInfo(for: itemID, audioTrackID: audioTrackID, allowsDirectPlay: audioTrackID == nil)
        if let media = response.mediaSources?.first(where: { $0.isSupportsDirectPlay == true }), let id = media.id {
            guard Self.hasSeparateSubtitles(media) else {
                return PlaybackSource(
                    itemID: itemID, sourceID: id, sessionID: response.playSessionID,
                    url: directURL(itemID: itemID, media: media, sessionID: response.playSessionID), method: .directPlay
                )
            }
            // The player can't see subtitle files next to the movie. A repackaged stream includes them.
            let repackaged = try await playbackInfo(for: itemID, audioTrackID: nil, allowsDirectPlay: false)
            return try stream(from: repackaged, itemID: itemID)
        }
        return try stream(from: response, itemID: itemID)
    }

    private func playbackInfo(
        for itemID: String, audioTrackID: Int?, allowsDirectPlay: Bool
    ) async throws -> PlaybackInfoResponse {
        let response = try await send(Paths.getPostedPlaybackInfo(itemID: itemID, PlaybackInfoDto(
            audioStreamIndex: audioTrackID,
            deviceProfile: AppleTVProfile.device,
            enableDirectPlay: allowsDirectPlay,
            enableDirectStream: true,
            enableTranscoding: true,
            maxStreamingBitrate: AppleTVProfile.maxBitrate,
            // Off to start. A default picture subtitle would otherwise force a re-encode.
            subtitleStreamIndex: -1,
            userID: userID
        )))
        guard response.errorCode == nil else { throw JellyfinError.cannotPlay }
        return response
    }

    /// A stream the server prepares, by repackaging or transcoding.
    private func stream(from response: PlaybackInfoResponse, itemID: String) throws -> PlaybackSource {
        guard let media = response.mediaSources?.first(where: { $0.transcodingURL != nil }),
              let sourceID = media.id, let path = media.transcodingURL, let url = client.url(path: path)
        else { throw JellyfinError.cannotPlay }
        let reasons = Self.reasons(in: url)
        let audio = (media.mediaStreams ?? []).filter { $0.type == .audio }
        return PlaybackSource(
            itemID: itemID, sourceID: sourceID, sessionID: response.playSessionID, url: url,
            method: reasons.allSatisfy(Self.keepsVideo) ? .repackaged : .transcoded, reasons: reasons,
            audioTracks: audio.compactMap { stream in
                stream.index.map { AudioTrack(id: $0, name: stream.displayTitle ?? stream.language ?? "Track \($0)") }
            },
            audioTrackID: media.defaultAudioStreamIndex
        )
    }

    private static func hasSeparateSubtitles(_ media: MediaSourceInfo) -> Bool {
        (media.mediaStreams ?? []).contains {
            $0.type == .subtitle && $0.isExternal == true && $0.isTextSubtitleStream == true
        }
    }

    func movie(_ id: String) async throws -> MediaItem {
        guard let item = try await MediaItem(send(Paths.getItem(itemID: id, userID: userID))) else {
            throw JellyfinError.notJellyfin
        }
        return item
    }

    func report(_ report: PlaybackReport, for source: PlaybackSource) async throws {
        let ticks = Int(max(report.seconds, 0) * MediaItem.ticksPerSecond)
        guard report.event != .stopped else {
            let info = PlaybackStopInfo(
                itemID: source.itemID, mediaSourceID: source.sourceID, playSessionID: source.sessionID, positionTicks: ticks
            )
            return try await perform { _ = try await client.send(Paths.reportPlaybackStopped(info)) }
        }
        let info = PlaybackStateInfo(
            canSeek: true, isPaused: report.isPaused, itemID: source.itemID, mediaSourceID: source.sourceID,
            playMethod: source.method.reported, playSessionID: source.sessionID, positionTicks: ticks
        )
        let request = report.event == .started ? Paths.reportPlaybackStart(info) : Paths.reportPlaybackProgress(info)
        try await perform { _ = try await client.send(request) }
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

private extension PlaybackSource.Method {
    var reported: PlayMethod {
        switch self {
        case .directPlay: .directPlay
        case .repackaged: .directStream
        case .transcoded: .transcode
        }
    }
}
