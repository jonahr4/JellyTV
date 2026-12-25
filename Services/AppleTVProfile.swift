import JellyfinAPI

/// The formats Apple TV 4K can open, in the form Jellyfin asks for.
enum AppleTVProfile {
    static let containers = "mp4,m4v,mov"
    static let videoCodecs = "hevc,h264"
    static let audioCodecs = "eac3,ac3,aac,alac,flac,mp3"
    /// Audio Jellyfin can't pass through, such as DTS, becomes the first of these. It keeps 5.1 surround.
    static let hlsAudioCodecs = "eac3,ac3,aac,alac,flac"
    /// Dolby Vision profile 7 is left out. Apple TV can't play its second layer.
    static let videoRanges = [
        "SDR", "HDR10", "HDR10Plus", "HLG",
        "DOVI", "DOVIWithHDR10", "DOVIWithHDR10Plus", "DOVIWithHLG", "DOVIWithSDR",
    ].joined(separator: "|")
    /// High enough that Jellyfin never shrinks a 4K remux to save bandwidth.
    static let maxBitrate = 200_000_000

    static func device(simpleAudio: Bool = false, maxBitrate: Int = maxBitrate, maxWidth: Int? = nil) -> DeviceProfile {
        // Only when a lower resolution was picked. The server shrinks anything wider.
        let size = maxWidth.map { [condition(.width, .lessThanEqual, String($0))] } ?? []
        return DeviceProfile(
            codecProfiles: [
                CodecProfile(
                    codec: "h264",
                    conditions: [
                        condition(.videoProfile, .equalsAny, "high|main|baseline|constrained baseline"),
                        condition(.videoLevel, .lessThanEqual, "52"),
                        condition(.videoBitDepth, .lessThanEqual, "8"),
                        condition(.isInterlaced, .notEquals, "true"),
                    ] + size,
                    type: .video
                ),
                CodecProfile(
                    codec: "hevc",
                    conditions: [
                        condition(.videoProfile, .equalsAny, "main|main 10"),
                        condition(.videoLevel, .lessThanEqual, "156"),
                        condition(.videoRangeType, .equalsAny, videoRanges),
                        // Apple's player refuses HEVC tagged any other way. Jellyfin fixes the tag without re-encoding.
                        condition(.videoCodecTag, .equalsAny, "hvc1|dvh1", required: true),
                    ] + size,
                    type: .video
                ),
            ],
            directPlayProfiles: [
                DirectPlayProfile(audioCodec: audioCodecs, container: containers, type: .video, videoCodec: videoCodecs),
            ],
            maxStaticBitrate: maxBitrate,
            maxStreamingBitrate: maxBitrate,
            name: "Apple TV 4K",
            subtitleProfiles: [
                SubtitleProfile(container: containers, format: "mov_text", method: .embed),
                SubtitleProfile(format: "vtt", method: .hls),
            ],
            transcodingProfiles: [
                TranscodingProfile(
                    protocol: .hls,
                    audioCodec: simpleAudio ? "aac" : hlsAudioCodecs,
                    // MP4 segments. Apple only accepts HEVC and Dolby Vision in HLS this way.
                    container: "mp4",
                    context: .streaming,
                    enableSubtitlesInManifest: true,
                    maxAudioChannels: "8",
                    minSegments: 2,
                    type: .video,
                    videoCodec: videoCodecs
                ),
            ]
        )
    }

    private static func condition(
        _ property: ProfileConditionValue, _ type: ProfileConditionType, _ value: String, required: Bool = false
    ) -> ProfileCondition {
        ProfileCondition(condition: type, isRequired: required, property: property, value: value)
    }
}
