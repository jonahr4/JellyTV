import SwiftUI

struct SettingsView: View {
    let service: any JellyfinService
    let signOut: () async -> Void
    @Environment(AppSettings.self) private var settings
    @State private var server: ServerInfo?
    @State private var userName: String?
    @State private var asksToSignOut = false

    private var qualities: [(value: Int?, name: String)] {
        [(nil, StreamingQuality.name(nil))] + StreamingQuality.all.map { ($0.bitrate, StreamingQuality.name($0)) }
    }

    private var languages: [(value: String?, name: String)] {
        Language.common.map { ($0.code, $0.name) }
    }

    var body: some View {
        @Bindable var settings = settings
        Form {
            Section {
                ChoiceRow(title: "Quality", selection: $settings.maxBitrate, options: qualities)
                ChoiceRow(title: "Audio Language", selection: $settings.audioLanguage, options: [(nil, "Automatic")] + languages)
                ChoiceRow(
                    title: "Subtitles", selection: $settings.subtitleMode,
                    options: AppSettings.SubtitleMode.allCases.map { ($0, $0.name) }
                )
                if settings.subtitleMode == .always || settings.subtitleMode == .foreignAudio {
                    ChoiceRow(
                        title: "Subtitle Language", selection: $settings.subtitleLanguage,
                        options: Language.common.map { ($0.code, $0.name) }
                    )
                }
                Toggle("Play Next Episode", isOn: $settings.playsNextEpisode)
            } header: {
                Text("Playback")
            } footer: {
                Text("Lower quality makes the server convert the video. HDR always plays in Original.")
            }
            Section("Home") {
                Toggle("Recently Added", isOn: $settings.showsRecentlyAdded)
                Toggle("Suggestions", isOn: $settings.showsSuggestions)
                Toggle("Genres", isOn: $settings.showsGenres)
            }
            Section("Account") {
                LabeledContent("Server", value: server?.name ?? "")
                LabeledContent("Jellyfin Version", value: server?.version ?? "")
                LabeledContent("Signed In As", value: userName ?? "")
                LabeledContent("App Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                Button("Sign Out") { asksToSignOut = true }
            }
            Section("About") {
                NavigationLink("Privacy Policy") { DocumentView(title: "Privacy Policy", file: "PrivacyPolicy") }
                NavigationLink("Acknowledgements") { DocumentView(title: "Acknowledgements", file: "Acknowledgements") }
            }
        }
        .frame(maxWidth: 1100)
        .frame(maxWidth: .infinity)
        .task { server = try? await service.server() }
        .task { userName = try? await service.userName() }
        .alert("Sign out of this server?", isPresented: $asksToSignOut) {
            Button("Sign Out", role: .destructive) { Task { await signOut() } }
            Button("Cancel", role: .cancel) {}
        }
    }
}

private extension AppSettings.SubtitleMode {
    var name: String {
        switch self {
        case .automatic: "Automatic"
        case .off: "Off"
        case .foreignAudio: "For Other Languages"
        case .always: "Always"
        }
    }
}
