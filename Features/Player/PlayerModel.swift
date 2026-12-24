import AVFoundation
import Observation
import OSLog

/// Loads one movie into the player and reports whether it worked.
@MainActor @Observable
final class PlayerModel {
    enum State: Equatable {
        case loading, playing, finished
        case failed(String)
    }

    private enum Event: Sendable {
        case status(AVPlayerItem.Status), ended, brokeOff
    }

    private(set) var state = State.loading
    private(set) var source: PlaybackSource?
    let player = AVPlayer()

    private let item: MediaItem
    private let service: any JellyfinService
    private static let log = Logger(subsystem: "com.jonahrothman.jellytv", category: "playback")

    init(item: MediaItem, service: any JellyfinService) {
        self.item = item
        self.service = service
    }

    /// Runs until the movie ends, fails, or the task is cancelled.
    func run() async {
        state = .loading
        endJob()
        do {
            let source = try await service.playback(for: item.id)
            self.source = source
            // Closed while the server was getting ready. stop() already ran, so end the job here.
            guard !Task.isCancelled else { return endJob() }
            // No title or address, so logs are safe to share.
            Self.log.notice("\(source.method.rawValue, privacy: .public) \(source.reasons.joined(separator: ", "), privacy: .public)")
            Self.prepareAudio()
            let playerItem = AVPlayerItem(url: source.url)
            playerItem.externalMetadata = metadata(for: source)
            player.replaceCurrentItem(with: playerItem)
            await follow(playerItem)
        } catch is CancellationError {
            return
        } catch JellyfinError.cannotPlay {
            state = .failed("Apple TV can't play this file's format.")
        } catch {
            state = .failed("Check that the server is running, then try again.")
        }
    }

    func stop() {
        player.pause()
        player.replaceCurrentItem(with: nil)
        endJob()
    }

    /// Not tied to the screen, so it still finishes after the player closes.
    private func endJob() {
        guard let source else { return }
        self.source = nil
        Task { [service] in try? await service.endJob(for: source) }
    }

    private func follow(_ playerItem: AVPlayerItem) async {
        let (events, continuation) = AsyncStream.makeStream(of: Event.self)
        let status = playerItem.observe(\.status, options: [.initial, .new]) { item, _ in
            continuation.yield(.status(item.status))
        }
        let center = NotificationCenter.default
        let tokens = [
            (AVPlayerItem.didPlayToEndTimeNotification, Event.ended),
            (AVPlayerItem.failedToPlayToEndTimeNotification, .brokeOff),
        ].map { name, event in
            center.addObserver(forName: name, object: playerItem, queue: nil) { _ in continuation.yield(event) }
        }
        defer {
            status.invalidate()
            tokens.forEach(center.removeObserver)
        }
        for await event in events {
            switch event {
            case .status(.readyToPlay):
                guard state == .loading else { continue }
                state = .playing
                player.play()
            case .status(.failed), .brokeOff:
                let code = (playerItem.error as NSError?).map { "\($0.domain) \($0.code)" } ?? "unknown"
                Self.log.error("Player failed: \(code, privacy: .public)")
                state = .failed("Something went wrong while playing this movie.")
                return
            case .ended:
                state = .finished
                return
            case .status:
                continue
            }
        }
    }

    private static func prepareAudio() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .moviePlayback)
        try? session.setSupportsMultichannelContent(true)
    }

    /// Shown in the player's own info panel.
    private func metadata(for source: PlaybackSource) -> [AVMetadataItem] {
        [
            (AVMetadataIdentifier.commonIdentifierTitle, item.title),
            (.iTunesMetadataTrackSubTitle, source.method.rawValue),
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
