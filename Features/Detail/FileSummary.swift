import SwiftUI

/// One line about the file that will play: resolution, HDR, bitrate, and audio.
struct FileSummary: View {
    let version: MovieVersion
    let audio: AudioTrack?

    var body: some View {
        HStack(spacing: 16) {
            if let resolution = version.resolution { Badge(text: resolution) }
            if let range = version.dynamicRange { Badge(text: range.rawValue) }
            Text([version.bitrate.map(FileFormat.bitrate), version.videoCodec, audio?.name].compactMap(\.self).joined(separator: "  ·  "))
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }
}

private struct Badge: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.caption2).bold()
            .padding(.horizontal, 10)
            .padding(.vertical, 3)
            .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(.secondary, lineWidth: 2) }
    }
}

/// Everything known about the file, for the page behind the description.
struct FileDetails: View {
    let version: MovieVersion

    var body: some View {
        Grid(alignment: .topLeading, horizontalSpacing: 48, verticalSpacing: 14) {
            row("Video", video)
            row("Bitrate", version.bitrate.map(FileFormat.bitrate))
            row("File", [version.container, version.size.map(FileFormat.size)].compactMap(\.self).joined(separator: ", "))
            row("Audio", version.audioTracks.map(\.name).joined(separator: "\n"))
            row("Subtitles", version.subtitles.map(\.name).joined(separator: "\n"))
        }
        .font(.callout)
    }

    private var video: String {
        let size = version.width.flatMap { width in version.height.map { "\(width) × \($0)" } }
        return [version.resolution, size, version.videoCodec, version.dynamicRange?.rawValue].compactMap(\.self).joined(separator: ", ")
    }

    @ViewBuilder private func row(_ title: String, _ value: String?) -> some View {
        if let value, !value.isEmpty {
            GridRow {
                Text(title).foregroundStyle(.secondary)
                Text(value)
            }
        }
    }
}

enum FileFormat {
    static func bitrate(_ bits: Int) -> String {
        (Double(bits) / 1_000_000).formatted(.number.precision(.fractionLength(0...1))) + " Mbps"
    }

    static func size(_ bytes: Int) -> String {
        Int64(bytes).formatted(.byteCount(style: .file))
    }
}
