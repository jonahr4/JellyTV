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

/// Stand-in artwork made from an item's title.
private struct DrawnArtwork: View {
    let item: MediaItem
    let shape: Artwork.Shape

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            palette.background
            Circle()
                .fill(palette.accent)
                .frame(width: shape.size.width * 0.62)
                .offset(x: shape.size.width * 0.5, y: -shape.size.height * 0.42)
            // A movie's page already shows its name.
            if shape != .backdrop {
                Text(item.title)
                    .font(.system(.headline, design: .serif))
                    .foregroundStyle(palette.ink)
                    .multilineTextAlignment(.leading)
                    .padding(24)
                    .padding(.bottom, item.progress == nil ? 0 : 20)
            }
        }
        .frame(width: shape.size.width, height: shape.size.height)
        .clipped()
    }

    private var palette: (background: Color, accent: Color, ink: Color) {
        // String.hashValue changes every launch, which would make screenshots unstable.
        let seed = item.title.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) % 9973 }
        return Self.palettes[seed % Self.palettes.count]
    }

    private static let palettes: [(background: Color, accent: Color, ink: Color)] = [
        (rgb(0x7A2E1F), rgb(0xE0A458), rgb(0xFBF1E0)),
        (rgb(0x23392F), rgb(0xC9B458), rgb(0xF3EFDF)),
        (rgb(0xD9C7A3), rgb(0xB5432A), rgb(0x2B211A)),
        (rgb(0x2D2A26), rgb(0xC8553D), rgb(0xF2E9DC)),
        (rgb(0x9C6B30), rgb(0x3B2A1A), rgb(0xFFF6E5)),
        (rgb(0xB8BFA9), rgb(0x4A5D3A), rgb(0x20261A)),
    ]

    private static func rgb(_ hex: UInt32) -> Color {
        Color(
            red: Double(hex >> 16 & 0xFF) / 255,
            green: Double(hex >> 8 & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}
