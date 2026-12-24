import AVKit
import SwiftUI

struct PlayerView: View {
    @State private var model: PlayerModel
    @State private var attempt = 0
    @Environment(\.dismiss) private var dismiss

    init(item: MediaItem, service: any JellyfinService) {
        _model = State(initialValue: PlayerModel(item: item, service: service))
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
        .onDisappear { model.stop() }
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
