import AVFoundation
import Observation
import OSLog

/// Loads one movie into the player, keeps the server's resume position current, and reports what went wrong.
@MainActor @Observable
final class PlayerModel {
    enum State: Equatable {
        case loading, playing, finished
        case failed(String)
    }

    private enum Event: Sendable {
        case status(AVPlayerItem.Status), moved, ended, brokeOff, choiceMade
    }

    private(set) var state = State.loading
    private(set) var audioTracks: [AudioTrack] = []
    private(set) var audioTrackID: Int?
    private(set) var originalQuality: String?
    private(set) var lowerQualities: [StreamingQuality] = []
    var maxBitrate: Int? { choices.maxBitrate }
    let player = AVPlayer()

    private let item: MediaItem
    private let service: any JellyfinService
    private let reportInterval: Duration
    private let playlists = StreamPlaylists()
    private var start: Double?
    private var source: PlaybackSource?
    private var choices: PlaybackChoices
    @ObservationIgnored private var send: ((Event) -> Void)?
    private var hasStarted = false
    /// Turns subtitles on once the server has them. Nil again when that is done.
    @ObservationIgnored private var subtitles: Task<Void, Never>?
    /// The last good position. The player forgets it after a failure.
    private var position: Double
    private var reconnects = 0
    /// Reports go out one at a time, so a late progress report can't follow the stop.
    @ObservationIgnored private var lastReport: Task<Void, Never>?
    private static let log = Logger(subsystem: "com.jonahrothman.jellytv", category: "playback")

    init(
        item: MediaItem, startingAt start: Double? = nil, choices: PlaybackChoices = PlaybackChoices(),
        service: any JellyfinService, reportInterval: Duration = .seconds(10)
    ) {
        self.item = item
        self.start = start
        self.choices = choices
        self.service = service
        self.reportInterval = reportInterval
        position = start ?? 0
        // Otherwise the player can wait a long time for subtitles before it starts. See `showSubtitles`.
        player.appliesMediaSelectionCriteriaAutomatically = false
    }

    /// Runs until the movie ends, fails, or the task is cancelled.
    func run() async {
        reconnects = 0
        while !Task.isCancelled {
            state = .loading
            let outcome = await playOnce()
            guard outcome != .done else { return }
            // Pick up from the same place.
            start = position
            await finishSession()
            if outcome == .reconnect {
                reconnects += 1
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }

    /// The server sends one audio track at a time, so switching asks for a new stream.
    func chooseAudio(_ id: Int) {
        guard id != audioTrackID, state == .playing else { return }
        choices.audioTrackID = id
        send?(.choiceMade)
    }

    /// Nil goes back to the original. The server prepares each bitrate separately, so this asks for a new stream too.
    func chooseQuality(_ bitrate: Int?) {
        guard bitrate != choices.maxBitrate, state == .playing else { return }
        choices.maxBitrate = bitrate
        send?(.choiceMade)
    }

    /// Call when the player closes. Returns once the server has the final position.
    func stop() async {
        notePosition()
        player.pause()
        await finishSession()
        player.replaceCurrentItem(with: nil)
    }

    private enum Outcome {
        case done, reconnect, switchStream, simplifyAudio
    }

    private func playOnce() async -> Outcome {
        do {
            let source = try await service.playback(for: item.id, choices: choices)
            self.source = source
            audioTracks = source.audioTracks
            audioTrackID = source.audioTrackID
            originalQuality = source.originalQuality
            lowerQualities = source.lowerQualities
            hasStarted = false
            // Closed while the server was getting ready. stop() already ran, so end the job here.
            guard !Task.isCancelled else {
                await finishSession()
                return .done
            }
            // No title or address, so logs are safe to share.
            Self.log.notice("\(source.method.rawValue, privacy: .public) \(source.reasons.joined(separator: ", "), privacy: .public)")
            Self.prepareAudio()
            let asset = source.method == .directPlay ? AVURLAsset(url: source.url) : playlists.asset(for: source.url)
            let playerItem = AVPlayerItem(asset: asset)
            playerItem.externalMetadata = metadata
            player.replaceCurrentItem(with: playerItem)
            let reporting = Task { await reportRegularly() }
            defer { reporting.cancel() }
            return await follow(playerItem)
        } catch JellyfinError.cannotPlay {
            state = .failed("Apple TV can't play this file's format.")
        } catch JellyfinError.offline where canReconnect {
            return .reconnect
        } catch is CancellationError {
            return .done
        } catch {
            state = .failed("Check that the server is running, then try again.")
        }
        return .done
    }

    /// Only after something has played. A file that never opened won't get better.
    private var canReconnect: Bool {
        let hasPlayed = reconnects > 0 || position > (start ?? 0)
        return hasPlayed && reconnects < 3
    }

    private func follow(_ playerItem: AVPlayerItem) async -> Outcome {
        let (events, continuation) = AsyncStream.makeStream(of: Event.self)
        send = { continuation.yield($0) }
        let status = playerItem.observe(\.status, options: [.initial, .new]) { item, _ in
            continuation.yield(.status(item.status))
        }
        let paused = player.observe(\.timeControlStatus) { _, _ in continuation.yield(.moved) }
        let center = NotificationCenter.default
        let tokens = [
            (AVPlayerItem.didPlayToEndTimeNotification, Event.ended),
            (AVPlayerItem.failedToPlayToEndTimeNotification, .brokeOff),
            (AVPlayerItem.timeJumpedNotification, .moved),
        ].map { name, event in
            center.addObserver(forName: name, object: playerItem, queue: nil) { _ in continuation.yield(event) }
        }
        defer {
            send = nil
            subtitles?.cancel()
            subtitles = nil
            status.invalidate()
            paused.invalidate()
            tokens.forEach(center.removeObserver)
        }
        for await event in events {
            switch event {
            case .status(.readyToPlay):
                guard state == .loading else { continue }
                if let start, start > 0 {
                    await player.seek(to: CMTime(seconds: start, preferredTimescale: 600))
                }
                state = .playing
                hasStarted = true
                report(.started)
                player.play()
                subtitles = Task { await showSubtitles(in: playerItem) }
            case .moved:
                if hasStarted { report(.progress) }
            case .status(.failed), .brokeOff:
                let code = (playerItem.error as NSError?).map { "\($0.domain) \($0.code)" } ?? "unknown"
                Self.log.error("Player failed: \(code, privacy: .public)")
                // The server couldn't re-encode it, so go back to what worked.
                if choices.maxBitrate != nil {
                    choices.maxBitrate = nil
                    return .switchStream
                }
                if canReconnect { return .reconnect }
                // Jellyfin can send an empty first piece when it copies Dolby audio. AAC avoids that.
                if !hasStarted, !choices.simpleAudio, source?.method != .directPlay {
                    choices.simpleAudio = true
                    return .simplifyAudio
                }
                state = .failed("Something went wrong while playing this movie.")
                return .done
            case .ended:
                state = .finished
                return .done
            case .choiceMade:
                notePosition()
                player.pause()
                await rememberSubtitles(in: playerItem)
                return .switchStream
            case .status:
                continue
            }
        }
        return .done
    }

    /// The movie is already playing by now, so slow subtitles don't hold it up.
    private func showSubtitles(in playerItem: AVPlayerItem) async {
        defer { if !Task.isCancelled { subtitles = nil } }
        guard choices.subtitles != .off,
              let group = try? await playerItem.asset.loadMediaSelectionGroup(for: .legible) else { return }
        var index: Int?
        if case .track(let chosen) = choices.subtitles { index = chosen }
        if source?.method != .directPlay { await playlists.prepareSubtitles(index ?? 0) }
        // Someone may have used the player's own menu while this waited.
        guard !Task.isCancelled, playerItem.currentMediaSelection.selectedMediaOption(in: group) == nil else { return }
        if let index {
            if group.options.indices.contains(index) { playerItem.select(group.options[index], in: group) }
        } else {
            // Without a choice, the Apple TV's own subtitle settings decide.
            playerItem.selectMediaOptionAutomatically(in: group)
        }
    }

    /// Carries what was picked in the player's own menu over to the next stream.
    private func rememberSubtitles(in playerItem: AVPlayerItem) async {
        // Still waiting for them, so what the player shows isn't what was chosen.
        guard subtitles == nil else { return }
        guard let group = try? await playerItem.asset.loadMediaSelectionGroup(for: .legible) else { return }
        let selected = playerItem.currentMediaSelection.selectedMediaOption(in: group)
        choices.subtitles = selected.flatMap(group.options.firstIndex).map { .track($0) } ?? .off
    }

    /// Also keeps the server from ending the job while the movie is paused.
    private func reportRegularly() async {
        while !Task.isCancelled {
            try? await Task.sleep(for: reportInterval)
            if !Task.isCancelled, hasStarted { report(.progress) }
        }
    }

    private func notePosition() {
        guard hasStarted, player.currentItem?.status == .readyToPlay else { return }
        let seconds = player.currentTime().seconds
        if seconds.isFinite { position = seconds }
    }

    /// Failures are ignored. The next report catches the server up, and the movie keeps playing.
    private func report(_ event: PlaybackReport.Event) {
        guard let source else { return }
        notePosition()
        let report = PlaybackReport(event: event, seconds: position, isPaused: player.timeControlStatus == .paused)
        lastReport = Task { [service, lastReport] in
            await lastReport?.value
            try? await service.report(report, for: source)
        }
    }

    /// Sends the final position, or only ends the server's job if nothing ever played.
    private func finishSession() async {
        guard let source else { return }
        if hasStarted { report(.stopped) }
        self.source = nil
        hasStarted = false
        await lastReport?.value
        try? await service.endJob(for: source)
    }

    private static func prepareAudio() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .moviePlayback)
        try? session.setSupportsMultichannelContent(true)
    }

    /// Shown in the player's own info panel.
    private var metadata: [AVMetadataItem] {
        [
            (AVMetadataIdentifier.commonIdentifierTitle, item.title),
            (.commonIdentifierDescription, item.overview),
        ].map { identifier, value in
            let entry = AVMutableMetadataItem()
            entry.identifier = identifier
            entry.value = value as NSString
            entry.extendedLanguageTag = "und"
            return entry
        }
    }
}
