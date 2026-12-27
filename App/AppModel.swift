import Foundation
import Observation

/// Decides between sign-in and the library, and keeps the saved session in step.
@MainActor @Observable
final class AppModel {
    enum Phase {
        case signedOut
        case signedIn(any JellyfinService)
    }

    /// Builds a service for a server. The session is nil before sign-in.
    typealias Connect = @MainActor (URL, Session?, @escaping @Sendable () -> Void) -> any JellyfinService

    private(set) var phase = Phase.signedOut
    /// Fills in the address when someone has to sign in again.
    private(set) var lastServer: URL?

    @ObservationIgnored private let store: SessionStore
    @ObservationIgnored private let connect: Connect

    init(store: SessionStore, connect: @escaping Connect) {
        self.store = store
        self.connect = connect
        if let session = try? store.session() { open(session) }
    }

    func service(for server: URL) -> any JellyfinService {
        connect(server, nil) {}
    }

    /// A made-up library, for looking around without a server. Nothing about it is saved.
    func openDemo() {
        phase = .signedIn(FakeJellyfinService(mode: .demo))
    }

    /// A Keychain failure still lets someone in. They just sign in again next time.
    func signedIn(_ session: Session) {
        try? store.save(session)
        open(session)
    }

    /// Clears this Apple TV even when the server can't be told.
    func signOut() async {
        guard case .signedIn(let service) = phase else { return }
        try? await service.signOut()
        try? store.deleteSession()
        phase = .signedOut
    }

    private func open(_ session: Session) {
        lastServer = session.server
        phase = .signedIn(connect(session.server, session) { [weak self] in
            Task { @MainActor in self?.sessionEnded(session) }
        })
    }

    private func sessionEnded(_ session: Session) {
        // A late answer for an old session must not end a new one.
        guard (try? store.session()) == session else { return }
        try? store.deleteSession()
        phase = .signedOut
    }
}

extension AppSettings {
    /// Fake mode starts fresh and leaves the real settings alone.
    static func live(_ environment: [String: String] = ProcessInfo.processInfo.environment) -> AppSettings {
        guard FakeJellyfinService.fromEnvironment(environment) != nil else { return AppSettings() }
        let name = "com.jonahrothman.jellytv.fake"
        UserDefaults.standard.removePersistentDomain(forName: name)
        return AppSettings(store: UserDefaults(suiteName: name) ?? .standard)
    }
}

extension AppModel {
    static func live(_ environment: [String: String] = ProcessInfo.processInfo.environment) -> AppModel {
        guard let fake = FakeJellyfinService.fromEnvironment(environment) else {
            let store = SessionStore()
            let deviceID = (try? store.deviceID()) ?? UUID().uuidString
            return AppModel(store: store) { server, session, onSessionEnded in
                RemoteJellyfinService(
                    url: server, deviceID: deviceID, user: session, onSessionEnded: onSessionEnded
                )
            }
        }
        let store = SessionStore(service: "com.jonahrothman.jellytv.fake")
        if environment["JELLYTV_FAKE_RESET"] != nil || !fake.mode.startsSignedOut { try? store.deleteSession() }
        let model = AppModel(store: store) { _, _, _ in fake }
        if !fake.mode.startsSignedOut { model.phase = .signedIn(fake) }
        return model
    }
}
