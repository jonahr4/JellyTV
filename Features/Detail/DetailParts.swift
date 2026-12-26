import SwiftUI

/// A title's own logo, or its name when there isn't one.
struct TitleArt: View {
    let title: String
    let logo: ItemImage?
    @Environment(\.displayScale) private var scale
    private static let size = CGSize(width: 760, height: 240)

    var body: some View {
        if let logo {
            ServerImage(
                url: logo.fitting(width: Int(Self.size.width * scale), height: Int(Self.size.height * scale)), fills: false
            ) { name }
            .frame(width: Self.size.width, height: Self.size.height, alignment: .bottomLeading)
            .accessibilityElement()
            .accessibilityLabel(title)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("detail.title")
        } else {
            name.accessibilityIdentifier("detail.title")
        }
    }

    private var name: some View {
        Text(title).font(.largeTitle).bold().lineLimit(2)
    }
}

/// Fills the screen, darkened where the text sits.
struct Backdrop: View {
    let item: MediaItem

    var body: some View {
        Artwork(item: item, shape: .backdrop)
            .overlay {
                LinearGradient(
                    stops: [.init(color: .black.opacity(0.85), location: 0), .init(color: .clear, location: 0.7)],
                    startPoint: .leading, endPoint: .trailing
                )
                LinearGradient(
                    stops: [.init(color: .clear, location: 0.35), .init(color: .black.opacity(0.8), location: 1)],
                    startPoint: .top, endPoint: .bottom
                )
            }
    }
}

/// The start of the description. Selecting it opens the rest.
struct OverviewButton: View {
    let text: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(text)
                .font(.body)
                .lineLimit(3)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(OverviewButtonStyle())
        .frame(maxWidth: 1000)
        .accessibilityHint("Shows the full description")
    }
}

/// Looks like text until it has focus.
private struct OverviewButtonStyle: ButtonStyle {
    @Environment(\.isFocused) private var isFocused

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(20)
            .background(.white.opacity(isFocused ? 0.2 : 0), in: .rect(cornerRadius: 16))
            .padding(-20)
            .scaleEffect(isFocused && !configuration.isPressed ? 1.02 : 1)
            .animation(.easeOut(duration: 0.2), value: isFocused)
    }
}

/// The whole description, with everything known about the file.
struct OverviewView: View {
    let item: MediaItem
    let version: MovieVersion?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                Text(item.title).font(.title2).bold()
                Text(item.overview).font(.body)
                if let version { FileDetails(version: version).padding(.top, 16) }
            }
            .frame(maxWidth: 1100, alignment: .leading)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 60)
            .focusable()
        }
        .presentationBackground(.ultraThinMaterial)
    }
}
