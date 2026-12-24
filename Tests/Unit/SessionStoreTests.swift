import Foundation
import Security
import Testing
@testable import JellyTV

final class SessionStoreTests {
    private let store = SessionStore(service: "test.\(UUID().uuidString)")
    private let session = Session(
        server: URL(string: "http://media.test:8096")!, userID: "user-1", accessToken: "secret-token"
    )

    deinit {
        SecItemDelete([kSecClass: kSecClassGenericPassword, kSecAttrService: store.service] as CFDictionary)
    }

    @Test func startsSignedOut() throws {
        #expect(try store.session() == nil)
    }

    @Test func savedSessionCanBeReadByAnotherStore() throws {
        try store.save(session)
        #expect(try SessionStore(service: store.service).session() == session)
    }

    @Test func savingAgainReplacesTheSession() throws {
        try store.save(session)
        let other = Session(server: session.server, userID: "user-2", accessToken: "new-token")
        try store.save(other)
        #expect(try store.session() == other)
    }

    @Test func deletingSignsOut() throws {
        try store.save(session)
        try store.deleteSession()
        #expect(try store.session() == nil)
        // Signing out twice is harmless.
        try store.deleteSession()
    }

    @Test func deviceIDSurvivesSigningOut() throws {
        let id = try store.deviceID()
        #expect(!id.isEmpty)
        try store.save(session)
        try store.deleteSession()
        #expect(try SessionStore(service: store.service).deviceID() == id)
    }

    @Test func printingNeverShowsTheToken() {
        var dumped = ""
        dump(session, to: &dumped)
        dump([Optional(session)], to: &dumped)
        for text in ["\(session)", String(reflecting: session), "\([session])", "\(Optional(session) as Any)", dumped] {
            #expect(!text.contains("secret-token"))
        }
    }
}
