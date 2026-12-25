import SwiftUI

/// Sets up movie requests.
struct SeerrView: View {
    let service: any JellyfinService
    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss
    @State private var address = ""
    @State private var isChecking = false
    @State private var problem: String?

    var body: some View {
        VStack(spacing: 40) {
            VStack(spacing: 16) {
                Text("Requests").font(.title2).bold()
                Text("Connect Seerr to find and request movies you don't have. It uses the Jellyfin account you're signed in with.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            TextField("Seerr Address", text: $address, prompt: Text("Seerr Address"))
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .accessibilityIdentifier("seerr.address")
            Button(isChecking ? "Connecting" : "Connect") { Task { await connect() } }
                .disabled(isChecking || address.isEmpty)
            if settings.requestsServer != nil {
                Button("Turn Off Requests") {
                    settings.requestsServer = nil
                    dismiss()
                }
            }
            Text(problem ?? " ")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(width: 900)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .toolbar(.hidden, for: .tabBar)
        .onAppear { if address.isEmpty { address = settings.requestsServer?.absoluteString ?? service.suggestedRequestsAddress } }
    }

    private func connect() async {
        guard let url = ServerAddress.url(from: address) else {
            problem = "That doesn't look like a server address."
            return
        }
        problem = nil
        isChecking = true
        defer { isChecking = false }
        do {
            try await service.requestService(at: url).connect()
            settings.requestsServer = url
            dismiss()
        } catch is CancellationError {
        } catch RequestError.offline {
            problem = "Can't reach Seerr. Check the address and that it's running."
        } catch {
            problem = SeerrMessage.text(for: error)
        }
    }
}
