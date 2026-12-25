import SwiftUI

/// Round photos with names and roles. Selecting one opens that person's movies.
struct CastRow: View {
    let cast: [CastMember]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Cast").font(.headline)
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: 48) {
                    ForEach(cast) { CastCard(member: $0) }
                }
                .padding(.vertical, 28)
            }
            .scrollClipDisabled()
        }
        .focusSection()
    }
}

private struct CastCard: View {
    let member: CastMember
    @Environment(\.displayScale) private var scale
    private static let size = 200.0

    var body: some View {
        VStack(spacing: 20) {
            NavigationLink(value: member) {
                photo
                    .frame(width: Self.size, height: Self.size)
                    .clipShape(.circle)
            }
            .buttonBorderShape(.circle)
            .buttonStyle(.borderless)
            .accessibilityLabel(member.name)
            .accessibilityValue(member.role ?? "")

            VStack(spacing: 2) {
                Text(member.name).font(.caption)
                Text(member.role ?? " ").font(.caption2).foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .frame(width: Self.size + 30)
            .accessibilityHidden(true)
        }
    }

    @ViewBuilder private var photo: some View {
        if let photo = member.photo {
            ServerImage(url: photo.filling(width: Int(Self.size * scale), height: Int(Self.size * scale))) { placeholder }
        } else {
            placeholder
        }
    }

    private var placeholder: some View {
        ZStack {
            Rectangle().fill(.quaternary)
            Image(systemName: "person.fill").font(.title).foregroundStyle(.secondary)
        }
    }
}
