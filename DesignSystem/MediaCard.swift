import SwiftUI

/// Focusable artwork that opens an item, with its caption underneath.
struct MediaCard: View {
    let item: MediaItem
    var shape: Artwork.Shape = .poster
    /// For an episode listed on its show's page, where the show's name would only repeat.
    var isInItsShow = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            link {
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
            .accessibilityLabel(title)
            .accessibilityValue(item.kind == .movie ? item.remainingText ?? "" : detail ?? "")

            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.caption).lineLimit(1)
                Text(detail ?? " ")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(width: shape.size.width, alignment: .leading)
            .accessibilityHidden(true)
        }
    }

    @ViewBuilder private func link(@ViewBuilder _ label: () -> some View) -> some View {
        if isInItsShow {
            NavigationLink(value: EpisodeInShow(item: item), label: label)
        } else {
            NavigationLink(value: item, label: label)
        }
    }

    private var title: String {
        isInItsShow ? (item.episode?.listPrefix ?? "") + item.title : item.shelfTitle
    }

    private var detail: String? {
        guard isInItsShow else { return item.shelfDetail }
        return item.remainingText ?? [item.runtimeText, item.isWatched ? "Watched" : nil].compactMap(\.self).joined(separator: "  ·  ")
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
