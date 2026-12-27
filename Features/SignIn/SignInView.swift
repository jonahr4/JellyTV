import SwiftUI

/// First run: find the server, then approve a code on another device.
struct SignInView: View {
    let model: AppModel
    @State private var address: String
    @State private var isChecking = false
    @State private var problem: String?
    @State private var path = NavigationPath()

    struct FoundServer: Hashable {
        let url: URL
        let name: String
    }

    struct PasswordRoute: Hashable {
        let server: FoundServer
    }

    init(model: AppModel) {
        self.model = model
        _address = State(initialValue: model.lastServer?.absoluteString ?? "")
    }

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 40) {
                Text("Connect to Jellyfin").font(.title2).bold()
                TextField("Server Address", text: $address, prompt: Text("Server Address"))
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .accessibilityIdentifier("signin.address")
                    .onSubmit { Task { await check() } }
                Button("Continue") { Task { await check() } }
                    .disabled(isChecking || address.isEmpty)
                Button("Try the Demo") { model.openDemo() }
                // Keeps its space so the button doesn't jump when a message appears.
                Text(problem ?? " ")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(width: 900)
            .navigationDestination(for: FoundServer.self) { server in
                QuickConnectView(server: server, service: model.service(for: server.url)) {
                    model.signedIn($0)
                }
            }
            .navigationDestination(for: PasswordRoute.self) { route in
                PasswordView(serverName: route.server.name, service: model.service(for: route.server.url)) {
                    model.signedIn($0)
                }
            }
        }
    }

    private func check() async {
        guard !isChecking, !address.isEmpty else { return }
        guard let url = ServerAddress.url(from: address) else {
            problem = "That doesn't look like a server address."
            return
        }
        problem = nil
        isChecking = true
        defer { isChecking = false }
        do {
            let info = try await model.service(for: url).server()
            path.append(FoundServer(url: url, name: info.name))
        } catch {
            problem = Self.message(for: error)
        }
    }

    static func message(for error: any Error) -> String {
        switch error {
        case JellyfinError.notJellyfin: "Something answered, but it isn't Jellyfin."
        case JellyfinError.unsupportedVersion(let version):
            "This server runs Jellyfin \(version). Update it to \(RemoteJellyfinService.oldestSupportedVersion) or later."
        default: "Can't reach that server. Check the address and that the server is running."
        }
    }
}
