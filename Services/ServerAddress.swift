import Foundation

enum ServerAddress {
    /// Turns what someone typed into a server URL. Plain HTTP is assumed when no scheme is given.
    static func url(from text: String) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let full = trimmed.contains("://") ? trimmed : "http://" + trimmed
        guard var parts = URLComponents(string: full, encodingInvalidCharacters: false),
              let scheme = parts.scheme?.lowercased(), ["http", "https"].contains(scheme),
              let host = parts.host, !host.isEmpty,
              parts.user == nil, parts.password == nil
        else { return nil }
        parts.query = nil
        parts.fragment = nil
        return parts.url
    }
}
