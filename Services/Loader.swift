import Observation

/// Loads one value and tracks the state a screen has to draw.
@MainActor @Observable
final class Loader<Value: Sendable> {
    enum State {
        case loading
        case loaded(Value)
        case failed
    }

    private(set) var state: State = .loading
    private let fetch: @Sendable () async throws -> Value

    init(_ fetch: @escaping @Sendable () async throws -> Value) {
        self.fetch = fetch
    }

    func load() async {
        do {
            state = .loaded(try await fetch())
        } catch is CancellationError {
            return
        } catch {
            state = .failed
        }
    }

    func retry() async {
        state = .loading
        await load()
    }
}
