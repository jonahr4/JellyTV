import SwiftUI

struct SettingsView: View {
    let service: any JellyfinService
    let signOut: () async -> Void
    @State private var server: ServerInfo?
    @State private var asksToSignOut = false

    var body: some View {
        VStack(spacing: 40) {
            VStack(spacing: 8) {
                Text(server?.name ?? " ").font(.title2).bold()
                Text(server.map { "Jellyfin \($0.version)" } ?? " ")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Button("Sign Out") { asksToSignOut = true }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task { server = try? await service.server() }
        .alert("Sign out of this server?", isPresented: $asksToSignOut) {
            Button("Sign Out", role: .destructive) { Task { await signOut() } }
            Button("Cancel", role: .cancel) {}
        }
    }
}
