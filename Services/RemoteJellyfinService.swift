import Foundation
import Get
import JellyfinAPI

/// Talks to a real server. SDK types stay inside this file.
struct RemoteJellyfinService: JellyfinService {
    static let oldestSupportedVersion = "12.1"

    private let client: JellyfinClient

    /// `deviceID` should stay the same between launches once someone signs in.
    init(url: URL, deviceID: String, session: URLSessionConfiguration = .server) {
        client = JellyfinClient(
            configuration: .init(
                url: url,
                client: "JellyTV",
                deviceName: "Apple TV",
                deviceID: deviceID,
                version: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
            ),
            sessionConfiguration: session
        )
    }

    func server() async throws -> ServerInfo {
        let info: PublicSystemInfo
        do {
            info = try await client.send(Paths.getPublicSystemInfo).value
        } catch {
            throw Self.translate(error)
        }
        guard info.productName?.contains("Jellyfin") == true, let version = info.version else {
            throw JellyfinError.notJellyfin
        }
        guard version.compare(Self.oldestSupportedVersion, options: .numeric) != .orderedAscending else {
            throw JellyfinError.unsupportedVersion(version)
        }
        return ServerInfo(name: info.serverName ?? "Jellyfin", version: version)
    }

    func home() async throws -> HomeContent {
        throw JellyfinError.notSignedIn
    }

    func movies() async throws -> [MediaItem] {
        throw JellyfinError.notSignedIn
    }

    private static func translate(_ error: any Error) -> any Error {
        switch error {
        case is CancellationError:
            return error
        case let error as URLError:
            switch error.code {
            case .cancelled: return CancellationError()
            case .badServerResponse, .cannotParseResponse, .httpTooManyRedirects: return JellyfinError.notJellyfin
            default: return JellyfinError.offline
            }
        case APIError.unacceptableStatusCode(500...):
            // Jellyfin answers 503 while it starts.
            return JellyfinError.offline
        default:
            return JellyfinError.notJellyfin
        }
    }
}

extension URLSessionConfiguration {
    /// Fails sooner than the default 60 seconds and keeps nothing on disk.
    static var server: URLSessionConfiguration {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 10
        return configuration
    }
}
