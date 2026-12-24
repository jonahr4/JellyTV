import AVKit
import SwiftUI

struct PlayerView: View {
    @State private var model: PlayerModel
    @State private var attempt = 0
    @Environment(\.dismiss) private var dismiss
    /// Runs after the server knows the final position.
    private let onClosed: () async -> Void

    init(
        item: MediaItem, startingAt seconds: Double?, service: any JellyfinService,
        onClosed: @escaping () async -> Void
    ) {
        self.onClosed = onClosed
        _model = State(initialValue: PlayerModel(item: item, startingAt: seconds, service: service))
    }

    var body: some View {
        ZStack {
            Color.black
            switch model.state {
            case .loading:
                ProgressView()
            case .playing, .finished:
                SystemPlayer(player: model.player)
            case .failed(let reason):
                ContentUnavailableView {
                    Label("Can't Play This Movie", systemImage: "play.slash")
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

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        controller.player = player
        return controller
    }

    func updateUIViewController(_ controller: AVPlayerViewController, context: Context) {}
}
