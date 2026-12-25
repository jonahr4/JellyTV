import SwiftUI

/// The fallback when Quick Connect isn't an option. The password only ever lives in this view.
struct PasswordView: View {
    let serverName: String
    let service: any JellyfinService
    let onSignedIn: (Session) -> Void
    @State private var username = ""
    @State private var password = ""
    @State private var isSigningIn = false
    @State private var problem: String?

    var body: some View {
        VStack(spacing: 40) {
            Text("Sign In to \(serverName)").font(.title2).bold()
            TextField("Username", text: $username)
                .textContentType(.username)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .accessibilityIdentifier("signin.username")
            SecureField("Password", text: $password)
                .textContentType(.password)
                .onSubmit { Task { await signIn() } }
            // Jellyfin allows accounts without a password.
            Button("Sign In") { Task { await signIn() } }
                .disabled(isSigningIn || username.isEmpty)
            Text(problem ?? " ")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .frame(width: 900)
        .onDisappear { password = "" }
    }

    private func signIn() async {
        guard !isSigningIn, !username.isEmpty else { return }
        problem = nil
        isSigningIn = true
        defer { isSigningIn = false }
        do {
            onSignedIn(try await service.signIn(username: username, password: password))
        } catch JellyfinError.wrongPassword {
            password = ""
            problem = "That username or password isn't right."
        } catch {
            problem = "Can't reach the server. Try again."
        }
    }
}
