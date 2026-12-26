import AVKit
import SwiftUI

struct PlayerView: View {
    @State private var model: PlayerModel
    @State private var attempt = 0
    @Environment(\.dismiss) private var dismiss
    /// Runs after the server knows the final position.
    private let onClosed: () async -> Void

    init(
        item: MediaItem, startingAt seconds: Double?, choices: PlaybackChoices, service: any JellyfinService,
        settings: AppSettings,
        onClosed: @escaping () async -> Void
    ) {
        self.onClosed = onClosed
        _model = State(initialValue: PlayerModel(
            item: item, startingAt: seconds, choices: choices, service: service, settings: settings
        ))
    }

    var body: some View {
        ZStack {
            Color.black
            switch model.state {
            case .loading:
                ProgressView()
            case .playing, .finished:
                SystemPlayer(
                    player: model.player, audioTracks: model.audioTracks, audioTrackID: model.audioTrackID,
                    chooseAudio: model.chooseAudio, originalQuality: model.originalQuality,
                    lowerQualities: model.lowerQualities, maxBitrate: model.maxBitrate,
                    chooseQuality: model.chooseQuality, next: model.offered, playNext: model.playNext
                )
            case .failed(let reason):
                ContentUnavailableView {
                    Label(model.item.episode == nil ? "Can't Play This Movie" : "Can't Play This Episode", systemImage: "play.slash")
                } description: {
                    Text(reason)
                } actions: {
                    Button("Try Again") { attempt += 1 }
                    Button("Close") { dismiss() }
                }
            }
        }
        .ignoresSafeArea()
        .task(id: attempt) { await model.run() }
        .onChange(of: model.state) { if model.state == .finished { dismiss() } }
        .onDisappear {
            Task {
                await model.stop()
                await onClosed()
            }
        }
    }
}

/// Apple's standard tvOS player.
private struct SystemPlayer: UIViewControllerRepresentable {
    let player: AVPlayer
    let audioTracks: [AudioTrack]
    let audioTrackID: Int?
    let chooseAudio: (Int) -> Void
    let originalQuality: String?
    let lowerQualities: [StreamingQuality]
    let maxBitrate: Int?
    let chooseQuality: (Int?) -> Void
    /// Offered over the picture near the end.
    let next: MediaItem?
    let playNext: () -> Void

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        controller.player = player
        return controller
    }

    func updateUIViewController(_ controller: AVPlayerViewController, context: Context) {
        var menus: [UIMenu] = []
        // Subtitles, and audio inside directly played files, are already in the player's own menu.
        if audioTracks.count > 1 {
            menus.append(UIMenu(
                title: "Audio Track", image: UIImage(systemName: "speaker.wave.2"), options: .singleSelection,
                children: audioTracks.map { track in
                    UIAction(title: track.name, state: track.id == audioTrackID ? .on : .off) { _ in chooseAudio(track.id) }
                }
            ))
        }
        if !lowerQualities.isEmpty {
            let choices = [nil] + lowerQualities.map(Optional.some)
            menus.append(UIMenu(
                title: "Quality", image: UIImage(systemName: "slider.horizontal.3"), options: .singleSelection,
                children: choices.map { quality in
                    UIAction(
                        title: StreamingQuality.name(quality), subtitle: quality == nil ? originalQuality : nil,
                        state: quality?.bitrate == maxBitrate ? .on : .off
                    ) { _ in chooseQuality(quality?.bitrate) }
                }
            ))
        }
        controller.transportBarCustomMenuItems = menus
        controller.contextualActions = next == nil ? [] : [
            UIAction(title: "Next Episode", image: UIImage(systemName: "forward.end.fill")) { _ in playNext() },
        ]
    }
}
