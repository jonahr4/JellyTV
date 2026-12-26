import Foundation
import Testing
@testable import JellyTV

@MainActor
struct AppSettingsTests {
    private let store = UserDefaults(suiteName: "test-\(UUID().uuidString)")!
    private let version = MovieVersion(
        id: "v", audioTracks: [AudioTrack(id: 1, name: "Korean", language: "kor"), AudioTrack(id: 2, name: "French", language: "fre")],
        defaultAudioID: 1,
        subtitles: [SubtitleTrack(id: 3, name: "French", language: "fra"), SubtitleTrack(id: 4, name: "English", language: "eng")]
    )

    private func settings() -> AppSettings {
        let settings = AppSettings(store: store)
        settings.subtitleLanguage = "en"
        return settings
    }

    @Test func nothingChangesByDefault() {
        #expect(settings().applied(to: PlaybackChoices(), for: version) == PlaybackChoices(versionID: "v"))
    }

    @Test func preferredLanguagesPickTracks() {
        let settings = settings()
        settings.audioLanguage = "fr"
        settings.subtitleMode = .always
        let choices = settings.applied(to: PlaybackChoices(), for: version)
        #expect(choices.audioTrackID == 2)
        #expect(choices.subtitles == .track(1))
        settings.audioLanguage = "ko"
        #expect(settings.applied(to: PlaybackChoices(), for: version).audioTrackID == nil)
    }

    @Test func subtitlesOnlyForOtherLanguages() {
        let settings = settings()
        settings.subtitleMode = .foreignAudio
        #expect(settings.applied(to: PlaybackChoices(), for: version).subtitles == .track(1))
        settings.subtitleLanguage = "ko"
        #expect(settings.applied(to: PlaybackChoices(), for: version).subtitles == .off)
    }

    @Test func aPickOnThePageWins() {
        let settings = settings()
        settings.audioLanguage = "fr"
        settings.subtitleMode = .always
        let choices = settings.applied(to: PlaybackChoices(audioTrackID: 1, subtitles: .off), for: version)
        // The default needs no request, so it can still play directly.
        #expect(choices.audioTrackID == nil)
        #expect(choices.subtitles == .off)
    }

    @Test func hdrIgnoresTheQualityLimit() {
        let settings = settings()
        settings.maxBitrate = 5_000_000
        #expect(settings.applied(to: PlaybackChoices(), for: version).maxBitrate == 5_000_000)
        var hdr = version
        hdr.dynamicRange = .hdr
        #expect(settings.applied(to: PlaybackChoices(), for: hdr).maxBitrate == nil)
    }

    @Test func choicesCarryOverToTheNextEpisode() {
        // The same languages in another order.
        let next = MovieVersion(
            id: "n", audioTracks: [AudioTrack(id: 1, name: "French", language: "fre"), AudioTrack(id: 4, name: "Korean", language: "kor")],
            defaultAudioID: 4, subtitles: [SubtitleTrack(id: 6, name: "English", language: "eng")]
        )
        let settings = settings()
        var choices = settings.choices(after: PlaybackChoices(audioTrackID: 2, subtitles: .track(1)), for: version, in: next)
        #expect(choices == PlaybackChoices(versionID: "n", audioTrackID: 1, subtitles: .track(0)))
        // French subtitles aren't there, so it's left to Settings.
        choices = settings.choices(after: PlaybackChoices(subtitles: .track(0)), for: version, in: next)
        #expect(choices == PlaybackChoices(versionID: "n"))
        #expect(settings.choices(after: PlaybackChoices(subtitles: .off), for: version, in: next).subtitles == .off)
    }

    @Test func qualityCarriesOverToTheNextEpisode() {
        let settings = settings()
        settings.maxBitrate = 5_000_000
        var hdr = version
        hdr.dynamicRange = .hdr
        #expect(settings.choices(after: PlaybackChoices(maxBitrate: 2_500_000), for: version, in: version).maxBitrate == 2_500_000)
        // Someone went back to Original while watching.
        #expect(settings.choices(after: PlaybackChoices(), for: version, in: version).maxBitrate == nil)
        // HDR had no choice, so Settings decides again.
        #expect(settings.choices(after: PlaybackChoices(), for: hdr, in: version).maxBitrate == 5_000_000)
        #expect(settings.choices(after: PlaybackChoices(maxBitrate: 5_000_000), for: version, in: hdr).maxBitrate == nil)
    }

    @Test func choicesAreSaved() {
        let settings = settings()
        settings.maxBitrate = 5_000_000
        settings.audioLanguage = "fr"
        settings.subtitleMode = .off
        settings.showsGenres = false
        let saved = AppSettings(store: store)
        #expect(saved.maxBitrate == 5_000_000)
        #expect(saved.audioLanguage == "fr")
        #expect(saved.subtitleMode == .off)
        #expect(!saved.showsGenres && saved.showsSuggestions)
        saved.maxBitrate = nil
        #expect(AppSettings(store: store).maxBitrate == nil)
    }

    @Test(arguments: [("eng", "en"), ("fre", "fr"), ("fra", "fr"), ("ger", "de"), ("nob", "no"), ("en-US", "en"), ("kor", "ko")])
    func languageCodesMatch(file: String, expected: String) {
        #expect(Language.code(file) == expected)
    }
}
