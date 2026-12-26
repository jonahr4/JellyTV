import SwiftUI

/// Posters of movies and shows.
struct TitleGrid: View {
    let items: [MediaItem]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: 48)], spacing: 56) {
                ForEach(items) { MediaCard(item: $0) }
            }
            .padding(.vertical, 28)
        }
        .scrollClipDisabled()
    }
}
