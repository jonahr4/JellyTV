import SwiftUI

struct MovieDetailView: View {
    let item: MediaItem
    let service: any JellyfinService
    @State private var isPlaying = false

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
                Button(item.progress == nil ? "Play" : "Resume", systemImage: "play.fill") {
                    isPlaying = true
                }
                .padding(.top, 24)
            }
            .frame(maxWidth: 900, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .fullScreenCover(isPresented: $isPlaying) { PlayerView(item: item, service: service) }
    }
}
