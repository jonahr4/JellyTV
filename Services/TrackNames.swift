import Foundation
import JellyfinAPI

/// Names tracks by what they are. Titles inside files are often the name of whoever made the file.
enum TrackNames {
    static func audio(_ streams: [MediaStream]) -> [String] {
        unique(streams) { stream in
            let layout = switch stream.channels {
            case 1: "Mono"
            case 2: "Stereo"
            case 6: "5.1"
            case 8: "7.1"
            default: nil as String?
            }
            let format = [codec(stream), layout].compactMap(\.self).joined(separator: " ")
            let kind = isCommentary(stream) ? "Commentary" : nil
            return [language(stream), format, kind].compactMap(\.self).filter { !$0.isEmpty }.joined(separator: ", ")
        }
    }

    static func subtitles(_ streams: [MediaStream]) -> [String] {
        unique(streams) { stream in
            let kinds = [
                stream.isForced == true ? "Forced" : nil, stream.isHearingImpaired == true ? "SDH" : nil,
                isCommentary(stream) ? "Commentary" : nil,
            ]
            return ([language(stream) ?? "Unknown Language"] + kinds.compactMap(\.self)).joined(separator: ", ")
        }
    }

    /// Adds a number when two tracks would look the same.
    private static func unique(_ streams: [MediaStream], _ name: (MediaStream) -> String) -> [String] {
        let names = streams.map(name)
        var seen: [String: Int] = [:]
        return names.enumerated().map { index, name in
            guard !name.isEmpty else { return "Track \(index + 1)" }
            guard names.count(where: { $0 == name }) > 1 else { return name }
            seen[name, default: 0] += 1
            return "\(name) (\(seen[name]!))"
        }
    }

    private static func language(_ stream: MediaStream) -> String? {
        guard let code = stream.language, code != "und" else { return nil }
        return Locale.current.localizedString(forLanguageCode: code) ?? code
    }

    private static func isCommentary(_ stream: MediaStream) -> Bool {
        stream.title?.localizedCaseInsensitiveContains("commentary") == true
    }

    private static func codec(_ stream: MediaStream) -> String? {
        let profile = stream.profile ?? ""
        return switch stream.codec?.lowercased() {
        case "eac3": profile.contains("Atmos") ? "Dolby Atmos" : "Dolby Digital Plus"
        case "ac3": "Dolby Digital"
        case "truehd": profile.contains("Atmos") ? "Dolby Atmos" : "Dolby TrueHD"
        case "dts": profile.contains("HD") ? "DTS-HD" : "DTS"
        case let codec?: codec.uppercased()
        case nil: nil
        }
    }
}
