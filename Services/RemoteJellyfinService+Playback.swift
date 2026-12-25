import Foundation
import Get
import JellyfinAPI

extension RemoteJellyfinService {
    func playback(for itemID: String, choices: PlaybackChoices) async throws -> PlaybackSource {
        let response = try await playbackInfo(
            for: itemID, choices: choices, allowsDirectPlay: choices.audioTrackID == nil && !choices.simpleAudio
        )
        if let media = response.mediaSources?.first(where: { $0.isSupportsDirectPlay == true }), let id = media.id {
            guard Self.hasSeparateSubtitles(media) else {
                return PlaybackSource(
                    itemID: itemID, sourceID: id, sessionID: response.playSessionID,
                    url: directURL(itemID: itemID, media: media, sessionID: response.playSessionID), method: .directPlay,
                    originalQuality: Self.originalQuality(media), lowerQualities: Self.lowerQualities(media)
                )
            }
            // The player can't see subtitle files next to the movie. A repackaged stream includes them.
            let repackaged = try await playbackInfo(for: itemID, choices: choices, allowsDirectPlay: false)
            return try stream(from: repackaged, itemID: itemID)
        }
        return try stream(from: response, itemID: itemID)
    }

    private func playbackInfo(
        for itemID: String, choices: PlaybackChoices, allowsDirectPlay: Bool
    ) async throws -> PlaybackInfoResponse {
        let maxBitrate = choices.maxBitrate ?? AppleTVProfile.maxBitrate
        let response = try await send(Paths.getPostedPlaybackInfo(itemID: itemID, PlaybackInfoDto(
            audioStreamIndex: choices.audioTrackID,
            deviceProfile: AppleTVProfile.device(
                simpleAudio: choices.simpleAudio, maxBitrate: maxBitrate,
                maxWidth: StreamingQuality.matching(choices.maxBitrate)?.maxWidth
            ),
            enableDirectPlay: allowsDirectPlay,
            enableDirectStream: true,
            enableTranscoding: true,
            maxStreamingBitrate: maxBitrate,
            // Without this, Jellyfin ignores the audio and subtitle choices. A movie's main file shares its ID.
            mediaSourceID: choices.versionID ?? itemID,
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
              let sourceID = media.id, let path = media.transcodingURL,
              let url = client.url(path: path).map(Self.listingSubtitles)
        else { throw JellyfinError.cannotPlay }
        let reasons = Self.reasons(in: url)
        return PlaybackSource(
            itemID: itemID, sourceID: sourceID, sessionID: response.playSessionID, url: url,
            method: reasons.allSatisfy(Self.keepsVideo) ? .repackaged : .transcoded, reasons: reasons,
            audioTracks: AudioTrack.all(in: media),
            audioTrackID: media.defaultAudioStreamIndex,
            originalQuality: Self.originalQuality(media),
            lowerQualities: Self.lowerQualities(media)
        )
    }

    private static func lowerQualities(_ media: MediaSourceInfo) -> [StreamingQuality] {
        MovieVersion(media).map(StreamingQuality.lower) ?? []
    }

    private static func originalQuality(_ media: MediaSourceInfo) -> String? {
        let version = MovieVersion(media)
        let parts = [version?.resolution, version?.bitrate.map(FileFormat.bitrate)].compactMap(\.self)
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    private static func hasSeparateSubtitles(_ media: MediaSourceInfo) -> Bool {
        (media.mediaStreams ?? []).contains {
            $0.type == .subtitle && $0.isExternal == true && $0.isTextSubtitleStream == true
        }
    }

    func details(_ id: String) async throws -> MovieDetails {
        guard let details = try await MovieDetails(send(Paths.getItem(itemID: id, userID: userID)), server: url) else {
            throw JellyfinError.notJellyfin
        }
        return details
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
            // Lets Jellyfin remember the choice for next time.
            audioStreamIndex: source.audioTrackID, canSeek: true, isPaused: report.isPaused, itemID: source.itemID, mediaSourceID: source.sourceID,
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

    /// With no subtitle chosen, Jellyfin plans to draw one onto the picture and leaves them all out of the stream.
    /// Asking for separate ones puts every text subtitle in the player's menu, still off.
    static func listingSubtitles(in url: URL) -> URL {
        guard var parts = URLComponents(url: url, resolvingAgainstBaseURL: false), var items = parts.percentEncodedQueryItems,
              let method = items.firstIndex(where: { $0.name.lowercased() == "subtitlemethod" })
        else { return url }
        items[method].value = "Hls"
        parts.percentEncodedQueryItems = items
        return parts.url ?? url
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
