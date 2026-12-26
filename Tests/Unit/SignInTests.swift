import Foundation
import Synchronization
import Testing
@testable import JellyTV

@MainActor
struct SignInTests {
    private let session = Session(server: URL(string: "http://media.test")!, userID: "u", accessToken: "t")

    @Test func approvedCodeSignsIn() async {
        let service = ScriptedService([.success(nil), .success(nil), .success(session)])
        let model = QuickConnectModel(service: service, interval: .milliseconds(1))
        #expect(await model.run() == session)
        #expect(model.state == .waiting(code: "123456"))
    }

    @Test func expiredCodeIsReported() async {
        let model = QuickConnectModel(service: ScriptedService([.failure(.codeExpired)]), interval: .milliseconds(1))
        #expect(await model.run() == nil)
        #expect(model.state == .failed(.codeExpired))
    }

    @Test func quickConnectOffIsReported() async {
        let model = QuickConnectModel(service: ScriptedService([], start: .quickConnectOff), interval: .milliseconds(1))
        #expect(await model.run() == nil)
        #expect(model.state == .failed(.quickConnectOff))
    }

    @Test func shortDropoutKeepsTheCode() async {
        let service = ScriptedService([.failure(.offline), .failure(.offline), .success(session)])
        #expect(await QuickConnectModel(service: service, interval: .milliseconds(1)).run() == session)
    }

    @Test func losingTheServerIsReported() async {
        let service = ScriptedService(Array(repeating: .failure(.offline), count: 10))
        let model = QuickConnectModel(service: service, interval: .milliseconds(1))
        #expect(await model.run() == nil)
        #expect(model.state == .failed(.offline))
    }

    @Test func leavingStopsAsking() async throws {
        let service = ScriptedService(Array(repeating: .success(nil), count: 100_000))
        let model = QuickConnectModel(service: service, interval: .milliseconds(1))
        let task = Task { await model.run() }
        try await Task.sleep(for: .milliseconds(50))
        task.cancel()
        #expect(await task.value == nil)
        let count = service.checks
        try await Task.sleep(for: .milliseconds(50))
        #expect(service.checks == count)
    }

    @Test func savedSessionOpensTheLibrary() throws {
        let store = SessionStore(service: "test.\(UUID().uuidString)")
        defer { try? store.deleteSession() }
        let connect: AppModel.Connect = { _, _, _ in FakeJellyfinService(mode: .library) }
        let first = AppModel(store: store, connect: connect)
        guard case .signedOut = first.phase else { Issue.record("Expected sign-in"); return }
        first.signedIn(session)
        guard case .signedIn = AppModel(store: store, connect: connect).phase else {
            Issue.record("Expected the library after relaunch")
            return
        }
    }

    @Test func signingOutWorksEvenWhenTheServerIsGone() async throws {
        let store = SessionStore(service: "test.\(UUID().uuidString)")
        defer { try? store.deleteSession() }
        let model = AppModel(store: store) { _, _, _ in FakeJellyfinService(mode: .offline) }
        model.signedIn(session)
        await model.signOut()
        guard case .signedOut = model.phase else { Issue.record("Expected sign-in"); return }
        #expect(try store.session() == nil)
    }

    @Test func revokedSessionReturnsToSignIn() async throws {
        let store = SessionStore(service: "test.\(UUID().uuidString)")
        defer { try? store.deleteSession() }
        let ended = Mutex<(@Sendable () -> Void)?>(nil)
        let model = AppModel(store: store) { _, _, onSessionEnded in
            ended.withLock { $0 = onSessionEnded }
            return FakeJellyfinService(mode: .library)
        }
        model.signedIn(session)
        ended.withLock { $0 }?()
        try await Task.sleep(for: .milliseconds(100))
        guard case .signedOut = model.phase else { Issue.record("Expected sign-in"); return }
        #expect(try store.session() == nil)
        #expect(model.lastServer == session.server)
    }
}

/// Answers each check from a list, in order.
private final class ScriptedService: JellyfinService {
    private let answers: Mutex<[Result<Session?, JellyfinError>]>
    private let count = Mutex(0)
    private let start: JellyfinError?
    var checks: Int { count.withLock { $0 } }

    init(_ answers: [Result<Session?, JellyfinError>], start: JellyfinError? = nil) {
        self.answers = Mutex(answers)
        self.start = start
    }

    func startQuickConnect() async throws -> QuickConnectRequest {
        if let start { throw start }
        return QuickConnectRequest(code: "123456", secret: "s")
    }

    func finishQuickConnect(_ request: QuickConnectRequest) async throws -> Session? {
        count.withLock { $0 += 1 }
        return try answers.withLock { $0.isEmpty ? .failure(.offline) : $0.removeFirst() }.get()
    }

    func server() async throws -> ServerInfo { throw JellyfinError.offline }
    func signIn(username: String, password: String) async throws -> Session { throw JellyfinError.offline }
    func signOut() async throws { throw JellyfinError.offline }
    func home() async throws -> HomeContent { throw JellyfinError.offline }
    func homeRows() async throws -> [HomeRow] { [] }
    func userName() async throws -> String { "" }
    func movies() async throws -> [MediaItem] { throw JellyfinError.offline }
    func playback(for itemID: String, choices: PlaybackChoices) async throws -> PlaybackSource { throw JellyfinError.offline }
    func endJob(for source: PlaybackSource) async throws {}
    func details(_ id: String) async throws -> MovieDetails { throw JellyfinError.offline }
    func related(to item: MediaItem) async throws -> [MediaItem] { [] }
    func titles(with person: CastMember) async throws -> [MediaItem] { [] }
    func shows() async throws -> [MediaItem] { [] }
    func show(_ id: String) async throws -> ShowDetails { throw JellyfinError.offline }
    func episodes(of showID: String, in season: Season) async throws -> [MediaItem] { [] }
    func episode(after item: MediaItem) async throws -> MediaItem? { nil }
    func report(_ report: PlaybackReport, for source: PlaybackSource) async throws {}
}
