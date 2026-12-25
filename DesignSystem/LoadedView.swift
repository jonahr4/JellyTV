import SwiftUI

/// Shows loading and offline states so each screen only draws its content.
struct LoadedView<Value: Sendable, Content: View, Failure: View>: View {
    @State private var loader: Loader<Value>
    private let content: (Value) -> Content
    private let failure: (any Error) -> Failure

    init(
        _ fetch: @escaping @Sendable () async throws -> Value,
        @ViewBuilder content: @escaping (Value) -> Content,
        @ViewBuilder failure: @escaping (any Error) -> Failure
    ) {
        _loader = State(initialValue: Loader(fetch))
        self.content = content
        self.failure = failure
    }

    var body: some View {
        Group {
            switch loader.state {
            case .loading:
                ProgressView()
            case .loaded(let value):
                content(value)
            case .failed(let error):
                ContentUnavailableView {
                    failure(error)
                } actions: {
                    Button("Try Again") { Task { await loader.retry() } }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task { await loader.load() }
    }
}

extension LoadedView where Failure == ServerFailure {
    init(_ fetch: @escaping @Sendable () async throws -> Value, @ViewBuilder content: @escaping (Value) -> Content) {
        self.init(fetch, content: content) { _ in ServerFailure() }
    }
}

struct ServerFailure: View {
    var body: some View {
        Label("Can't Reach Your Server", systemImage: "wifi.exclamationmark")
        Text("Check that Tailscale is on and the server is running.").font(.callout).foregroundStyle(.secondary)
    }
}
