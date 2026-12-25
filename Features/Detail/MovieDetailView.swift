import SwiftUI

struct MovieDetailView: View {
    let service: any JellyfinService
    @State private var item: MediaItem
    @State private var playback: Playback?

    private struct Playback: Identifiable {
        let id = UUID()
        let start: Double?
    }

    init(item: MediaItem, service: any JellyfinService) {
        self.service = service
        _item = State(initialValue: item)
    }

    var body: some View {
        HStack(alignment: .center, spacing: 80) {
            Artwork(item: item, shape: .largePoster)
                .clipShape(.rect(cornerRadius: 16))
            VStack(alignment: .leading, spacing: 24) {
                Text(item.title).font(.title2).bold()
                    .accessibilityIdentifier("detail.title")
                Text(item.detailText)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Text(item.overview).font(.body)
                HStack(spacing: 32) {
                    Button(item.resumeSeconds == nil ? "Play" : "Resume", systemImage: "play.fill") {
                        playback = Playback(start: item.resumeSeconds)
                    }
                    if item.resumeSeconds != nil {
                        Button("Start Over", systemImage: "arrow.counterclockwise") {
                            playback = Playback(start: nil)
                        }
                    }
                }
                .padding(.top, 24)
            }
            .frame(maxWidth: 900, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .fullScreenCover(item: $playback) { playback in
            PlayerView(item: item, startingAt: playback.start, service: service) {
                if let updated = try? await service.movie(item.id) { item = updated }
            }
        }
    }
}
