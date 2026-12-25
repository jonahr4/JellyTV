import Observation

/// Gets a code, then keeps asking the server whether it was approved.
@MainActor @Observable
final class QuickConnectModel {
    enum State: Equatable {
        case loading
        case waiting(code: String)
        case failed(JellyfinError)
    }

    private(set) var state = State.loading
    private let service: any JellyfinService
    private let interval: Duration
    /// A brief dropout shouldn't throw away a code someone is typing.
    private let allowedMisses = 3

    init(service: any JellyfinService, interval: Duration = .seconds(3)) {
        self.service = service
        self.interval = interval
    }

    /// Returns the session once approved. Returns nil after a failure or when cancelled.
    func run() async -> Session? {
        state = .loading
        do {
            let request = try await service.startQuickConnect()
            state = .waiting(code: request.code)
            var misses = 0
            while true {
                try await Task.sleep(for: interval)
                do {
                    if let session = try await service.finishQuickConnect(request) { return session }
                    misses = 0
                } catch JellyfinError.offline where misses < allowedMisses {
                    misses += 1
                }
            }
        } catch is CancellationError {
            return nil
        } catch {
            state = .failed(error as? JellyfinError ?? .offline)
            return nil
        }
    }
}
