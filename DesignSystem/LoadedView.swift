import SwiftUI

/// Shows loading and offline states so each screen only draws its content.
struct LoadedView<Value: Sendable, Content: View>: View {
    @State private var loader: Loader<Value>
    private let content: (Value) -> Content

    init(
        _ fetch: @escaping @Sendable () async throws -> Value,
        @ViewBuilder content: @escaping (Value) -> Content
    ) {
        _loader = State(initialValue: Loader(fetch))
        self.content = content
    }

    var body: some View {
        Group {
            switch loader.state {
            case .loading:
                ProgressView()
            case .loaded(let value):
                content(value)
            case .failed:
                ContentUnavailableView {
                    Label("Can't Reach Your Server", systemImage: "wifi.exclamationmark")
                } description: {
                    Text("Check that the server is running and that this Apple TV can reach it.")
                } actions: {
                    Button("Try Again") { Task { await loader.retry() } }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task { await loader.load() }
    }
}
