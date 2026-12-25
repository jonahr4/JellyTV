import SwiftUI

/// Focusable artwork that opens an item, with its caption underneath.
struct MediaCard: View {
    let item: MediaItem
    var shape: Artwork.Shape = .poster

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            NavigationLink(value: item) {
                Artwork(item: item, shape: shape)
                    .overlay(alignment: .bottom) {
                        if let progress = item.progress {
                            ProgressView(value: progress)
                                .tint(.white)
                                .padding(.horizontal, 24)
                                .padding(.bottom, 14)
                                .frame(maxWidth: .infinity)
                                .padding(.top, 60)
                                // Keeps the bar visible over bright artwork.
                                .background(LinearGradient(colors: [.clear, .black.opacity(0.6)], startPoint: .top, endPoint: .bottom))
                        }
                    }
            }
            .buttonStyle(.card)
            .accessibilityLabel(item.title)
            .accessibilityValue(item.remainingText ?? "")

            VStack(alignment: .leading, spacing: 2) {
                Text(item.title).font(.caption).lineLimit(1)
                Text(item.remainingText ?? item.year.map(String.init) ?? " ")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .frame(width: shape.size.width, alignment: .leading)
            .accessibilityHidden(true)
        }
    }
}

struct MediaRow: View {
    let title: String
    let items: [MediaItem]
    var shape: Artwork.Shape = .poster

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.headline)
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: 48) {
                    ForEach(items) { MediaCard(item: $0, shape: shape) }
                }
                .padding(.vertical, 28)
            }
            // Lets a focused card grow past the row's edges.
            .scrollClipDisabled()
        }
        .focusSection()
    }
}
