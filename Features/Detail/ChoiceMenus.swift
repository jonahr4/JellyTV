import SwiftUI

/// Picks a version, audio, and subtitles before playing. A menu with one choice stays hidden.
struct ChoiceMenus: View {
    let versions: [MovieVersion]
    let version: MovieVersion
    @Binding var choices: PlaybackChoices

    var body: some View {
        if versions.count > 1 {
            menu("Version", icon: "film.stack", selection: versionID, options: versions.map { ($0.id, $0.name) })
        }
        if version.audioTracks.count > 1 {
            menu("Audio", icon: "speaker.wave.2", selection: audioID, options: version.audioTracks.map { (Optional($0.id), $0.name) })
        }
        if !version.subtitles.isEmpty {
            menu("Subtitles", icon: "captions.bubble", selection: subtitles, options: subtitleOptions)
        }
    }

    private func menu<Value: Hashable>(
        _ title: String, icon: String, selection: Binding<Value>, options: [(value: Value, name: String)]
    ) -> some View {
        Menu {
            Picker(title, selection: selection) {
                ForEach(options, id: \.value) { Text($0.name).tag($0.value) }
            }
        } label: {
            Label(title, systemImage: icon).labelStyle(.iconOnly)
        }
        .accessibilityLabel(title)
        .accessibilityValue(options.first { $0.value == selection.wrappedValue }?.name ?? "")
    }

    private var versionID: Binding<String> {
        Binding { version.id } set: { id in
            guard id != version.id else { return }
            // Track numbers belong to one file.
            choices = PlaybackChoices(versionID: id)
        }
    }

    private var audioID: Binding<Int?> {
        Binding { choices.audioTrackID ?? version.defaultAudioID } set: { id in
            // The file's own default can still play directly.
            choices.audioTrackID = id == version.defaultAudioID ? nil : id
        }
    }

    private var subtitles: Binding<PlaybackChoices.Subtitles?> {
        Binding { choices.subtitles } set: { choices.subtitles = $0 }
    }

    private var subtitleOptions: [(value: PlaybackChoices.Subtitles?, name: String)] {
        [(nil, "Automatic"), (.off, "Off")] + version.subtitles.enumerated().map { (.track($0.offset), $0.element.name) }
    }
}
