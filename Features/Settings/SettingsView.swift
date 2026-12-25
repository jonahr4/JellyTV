import SwiftUI

struct SettingsView: View {
    let service: any JellyfinService
    let signOut: () async -> Void
    @Environment(AppSettings.self) private var settings
    @State private var server: ServerInfo?
    @State private var userName: String?
    @State private var asksToSignOut = false

    var body: some View {
        @Bindable var settings = settings
        Form {
            Section {
                Picker("Quality", selection: $settings.maxBitrate) {
                    ForEach([nil] + StreamingQuality.bitrates.map(Optional.some), id: \.self) { Text(StreamingQuality.name($0)).tag($0) }
                }
                Picker("Audio Language", selection: $settings.audioLanguage) {
                    Text("Automatic").tag(String?.none)
                    ForEach(Language.common, id: \.code) { Text($0.name).tag(Optional($0.code)) }
                }
                Picker("Subtitles", selection: $settings.subtitleMode) {
                    ForEach(AppSettings.SubtitleMode.allCases, id: \.self) { Text($0.name) }
                }
                if settings.subtitleMode == .always || settings.subtitleMode == .foreignAudio {
                    Picker("Subtitle Language", selection: $settings.subtitleLanguage) {
                        ForEach(Language.common, id: \.code) { Text($0.name).tag($0.code) }
                    }
                }
            } header: {
                Text("Playback")
            } footer: {
                Text("Lower quality makes the server convert the video. HDR movies always play in Original.")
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
                Button("Sign Out", role: .destructive) { asksToSignOut = true }
            }
        }
        .pickerStyle(.navigationLink)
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
