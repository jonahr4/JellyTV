import Foundation
import JellyfinAPI

extension RemoteJellyfinService {
    /// Most people run both on the same machine, and this is Seerr's usual port.
    var suggestedRequestsAddress: String {
        url.host().map { "http://\($0):5055" } ?? ""
    }

    func requestService(at server: URL) -> any RequestService {
        SeerrService(server: server) { [self] code in
            try await perform { _ = try await client.send(Paths.authorizeQuickConnect(code: code, userID: userID)) }
        }
    }
}
