import SwiftUI

/// A picture from the server. Stays quiet while loading, and shows the fallback only when there is nothing to load.
struct ServerImage<Fallback: View>: View {
    let url: URL
    /// Off for logos, which must not be cropped and look odd with a box behind them.
    var fills = true
    @ViewBuilder let fallback: Fallback
    @State private var loaded: Loaded?

    private struct Loaded {
        let url: URL
        let image: UIImage?
    }

    var body: some View {
        // Ignores a picture left over from an earlier address.
        let current = loaded.flatMap { $0.url == url ? $0 : nil }
        ZStack {
            if let image = current?.image ?? ImageStore.shared.cached(url) {
                Image(uiImage: image).resizable().aspectRatio(contentMode: fills ? .fill : .fit)
                    .transition(.opacity)
            } else if current != nil {
                fallback
            } else if fills {
                Rectangle().fill(.quaternary)
            }
        }
        .task(id: url) {
            guard ImageStore.shared.cached(url) == nil else { return }
            let image = await ImageStore.shared.image(url)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) { loaded = Loaded(url: url, image: image) }
        }
    }
}
