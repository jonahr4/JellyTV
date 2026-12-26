import Foundation
import Observation

/// Choices that apply to everything played. Saved on this Apple TV.
@MainActor @Observable
final class AppSettings {
    enum SubtitleMode: String, CaseIterable, Sendable {
        case automatic, off, foreignAudio, always
    }

    /// In bits per second. Nil plays the original.
    var maxBitrate: Int? { didSet { store.set(maxBitrate, forKey: "maxBitrate") } }
    /// Two letters, such as "en". Nil leaves it to Jellyfin.
    var audioLanguage: String? { didSet { store.set(audioLanguage, forKey: "audioLanguage") } }
    var subtitleMode: SubtitleMode { didSet { store.set(subtitleMode.rawValue, forKey: "subtitleMode") } }
    var subtitleLanguage: String { didSet { store.set(subtitleLanguage, forKey: "subtitleLanguage") } }
    /// Goes on to the next episode by itself.
    var playsNextEpisode: Bool { didSet { store.set(playsNextEpisode, forKey: "playsNextEpisode") } }
    var showsRecentlyAdded: Bool { didSet { store.set(showsRecentlyAdded, forKey: "showsRecentlyAdded") } }
    var showsSuggestions: Bool { didSet { store.set(showsSuggestions, forKey: "showsSuggestions") } }
    var showsGenres: Bool { didSet { store.set(showsGenres, forKey: "showsGenres") } }

    @ObservationIgnored private let store: UserDefaults

    init(store: UserDefaults = .standard) {
        self.store = store
        maxBitrate = store.object(forKey: "maxBitrate") as? Int
        audioLanguage = store.string(forKey: "audioLanguage")
        subtitleMode = store.string(forKey: "subtitleMode").flatMap(SubtitleMode.init) ?? .automatic
        subtitleLanguage = store.string(forKey: "subtitleLanguage") ?? Language.code(Locale.preferredLanguages.first) ?? "en"
        playsNextEpisode = store.object(forKey: "playsNextEpisode") as? Bool ?? true
        showsRecentlyAdded = store.object(forKey: "showsRecentlyAdded") as? Bool ?? true
        showsSuggestions = store.object(forKey: "showsSuggestions") as? Bool ?? true
        showsGenres = store.object(forKey: "showsGenres") as? Bool ?? true
    }

    /// Fills in whatever wasn't picked on the movie's page.
    func applied(to picked: PlaybackChoices, for version: MovieVersion) -> PlaybackChoices {
        var choices = picked
        choices.versionID = version.id
        // Lowering an HDR movie would get its colors wrong. See `StreamingQuality`.
        if choices.maxBitrate == nil, version.dynamicRange == nil { choices.maxBitrate = maxBitrate }
        let original = version.audioTracks.first { $0.id == version.defaultAudioID }
        if choices.audioTrackID == nil, let audioLanguage, Language.code(original?.language) != audioLanguage {
            choices.audioTrackID = version.audioTracks.first { Language.code($0.language) == audioLanguage }?.id
        }
        if choices.subtitles == nil {
            let heard = version.audioTracks.first { $0.id == choices.audioTrackID } ?? original
            choices.subtitles = subtitles(in: version, heard: Language.code(heard?.language))
        }
        // The file's own default can still play directly.
        if choices.audioTrackID == version.defaultAudioID { choices.audioTrackID = nil }
        return choices
    }

    /// Carries what someone picked for one episode over to the next. Track numbers belong to one file, so this goes by
    /// language and name.
    func choices(after picked: PlaybackChoices, for old: MovieVersion?, in new: MovieVersion) -> PlaybackChoices {
        var choices = PlaybackChoices(maxBitrate: picked.maxBitrate)
        if let track = old?.audioTracks.first(where: { $0.id == picked.audioTrackID ?? old?.defaultAudioID }) {
            choices.audioTrackID = (new.audioTracks.first { $0.name == track.name && $0.language == track.language }
                ?? new.audioTracks.first { $0.language != nil && $0.language == track.language })?.id
        }
        switch picked.subtitles {
        case .off: choices.subtitles = .off
        case .track(let index):
            guard let track = old.flatMap({ $0.subtitles.indices.contains(index) ? $0.subtitles[index] : nil }) else { break }
            choices.subtitles = (new.subtitles.firstIndex { $0.name == track.name && $0.language == track.language }
                ?? new.subtitles.firstIndex { $0.language != nil && $0.language == track.language }).map { .track($0) }
        case nil: break
        }
        var applied = applied(to: choices, for: new)
        // Original was picked, even if Settings says otherwise.
        if new.dynamicRange != nil || (picked.maxBitrate == nil && old?.dynamicRange == nil) { applied.maxBitrate = nil }
        return applied
    }

    private func subtitles(in version: MovieVersion, heard: String?) -> PlaybackChoices.Subtitles? {
        let track = version.subtitles.firstIndex { Language.code($0.language) == subtitleLanguage }
        return switch subtitleMode {
        case .automatic: nil
        case .off: .off
        case .always: track.map { .track($0) }
        case .foreignAudio: heard == nil || heard == subtitleLanguage ? .off : track.map { .track($0) }
        }
    }
}

enum Language {
    static let common = ["ar", "zh", "da", "nl", "en", "fi", "fr", "de", "he", "hi", "it", "ja", "ko", "no", "pl", "pt", "ru", "es", "sv", "tr", "uk"]
        .map { (code: $0, name: Locale.current.localizedString(forLanguageCode: $0) ?? $0) }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }

    /// Files use three-letter codes, sometimes an older form such as "fre". This makes them two letters.
    static func code(_ language: String?) -> String? {
        guard let language, !language.isEmpty, language != "und" else { return nil }
        let older = ["fre": "fr", "ger": "de", "dut": "nl", "chi": "zh", "nob": "no", "nb": "no"]
        let code = Locale.Language(identifier: language).languageCode
        return older[language] ?? code.flatMap { older[$0.identifier] ?? $0.identifier(.alpha2) ?? $0.identifier }
    }
}
