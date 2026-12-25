import SwiftUI

struct QuickConnectView: View {
    let server: SignInView.FoundServer
    let onSignedIn: (Session) -> Void
    @State private var model: QuickConnectModel
    @State private var attempt = 0

    init(server: SignInView.FoundServer, service: any JellyfinService, onSignedIn: @escaping (Session) -> Void) {
        self.server = server
        self.onSignedIn = onSignedIn
        _model = State(initialValue: QuickConnectModel(service: service))
    }

    var body: some View {
        Group {
            switch model.state {
            case .loading:
                ProgressView()
            case .waiting(let code):
                VStack(spacing: 48) {
                    Text("Sign In to \(server.name)").font(.title2).bold()
                    Text(code)
                        .font(.system(size: 160, weight: .semibold))
                        .monospacedDigit()
                        .kerning(16)
                        .accessibilityLabel(code.map(String.init).joined(separator: " "))
                        .accessibilityIdentifier("signin.code")
                    Text("In Jellyfin on your phone or computer, open your profile, choose Quick Connect, and enter this code.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(width: 900)
                    passwordLink
                }
            case .failed(let error):
                failure(error)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // Leaving the screen cancels this, which stops asking the server.
        .task(id: attempt) {
            if let session = await model.run() { onSignedIn(session) }
        }
    }

    private func failure(_ error: JellyfinError) -> some View {
        let text = Self.text(for: error)
        return ContentUnavailableView {
            Label(text.title, systemImage: text.image)
        } description: {
            Text(text.detail)
        } actions: {
            Button(text.action) { attempt += 1 }
            passwordLink
        }
    }

    private var passwordLink: some View {
        NavigationLink("Use a Password", value: SignInView.PasswordRoute(server: server))
    }

    private static func text(for error: JellyfinError) -> (title: String, image: String, detail: String, action: String) {
        switch error {
        case .codeExpired:
            ("Code Expired", "clock", "Get a new one to keep going.", "Get New Code")
        case .quickConnectOff:
            ("Quick Connect Is Off", "lock", "Use a password, or turn it on in your Jellyfin server's settings.", "Try Again")
        default:
            ("Can't Reach Your Server", "wifi.exclamationmark", "Check that the server is running.", "Try Again")
        }
    }
}
