import Foundation
import Observation

/// Choices that apply to every movie. Saved on this Apple TV.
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
    var showsRecentlyAdded: Bool { didSet { store.set(showsRecentlyAdded, forKey: "showsRecentlyAdded") } }
    var showsSuggestions: Bool { didSet { store.set(showsSuggestions, forKey: "showsSuggestions") } }
    var showsGenres: Bool { didSet { store.set(showsGenres, forKey: "showsGenres") } }

    /// Where to request movies. Nil hides the Requests tab.
    var requestsServer: URL? { didSet { store.set(requestsServer?.absoluteString, forKey: "requestsServer") } }

    @ObservationIgnored private let store: UserDefaults

    init(store: UserDefaults = .standard) {
        self.store = store
        requestsServer = store.string(forKey: "requestsServer").flatMap(URL.init)
        maxBitrate = store.object(forKey: "maxBitrate") as? Int
        audioLanguage = store.string(forKey: "audioLanguage")
        subtitleMode = store.string(forKey: "subtitleMode").flatMap(SubtitleMode.init) ?? .automatic
        subtitleLanguage = store.string(forKey: "subtitleLanguage") ?? Language.code(Locale.preferredLanguages.first) ?? "en"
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
