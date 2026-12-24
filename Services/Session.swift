import Foundation

/// A signed-in user on one server.
struct Session: Codable, Equatable, Sendable {
    let server: URL
    let userID: String
    let accessToken: String
}

/// Keeps the token out of anything that prints, logs, or dumps a session.
extension Session: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    var description: String { "Session(token hidden)" }
    var debugDescription: String { description }
    var customMirror: Mirror { Mirror(self, children: [:]) }
}
