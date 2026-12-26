import SwiftUI

/// The server's artwork for an item, or drawn artwork when there is none.
struct Artwork: View {
    enum Shape {
        case poster, wide, backdrop

        var size: CGSize {
            switch self {
            case .poster: CGSize(width: 250, height: 375)
            case .wide: CGSize(width: 480, height: 270)
            case .backdrop: CGSize(width: 1920, height: 1080)
            }
        }
    }

    let item: MediaItem
    let shape: Shape
    @Environment(\.displayScale) private var scale

    var body: some View {
        Group {
            if let image {
                let size = shape.size
                ServerImage(url: image.filling(width: Int(size.width * scale), height: Int(size.height * scale))) {
                    DrawnArtwork(item: item, shape: shape)
                }
            } else {
                DrawnArtwork(item: item, shape: shape)
            }
        }
        .frame(width: shape.size.width, height: shape.size.height)
        .clipped()
        .accessibilityHidden(true)
    }

    private var image: ItemImage? {
        switch shape {
        case .poster: item.poster
        case .wide: item.wideImage
        case .backdrop: item.backdrop
        }
    }
}
