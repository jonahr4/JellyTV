import SwiftUI

struct StoreSearchView: View {
    let store: any RequestService
    @State private var query = ""
    @State private var movies: [StoreMovie] = []
    @State private var problem: String?
    /// The text the results belong to.
    @State private var finished = ""

    var body: some View {
        ScrollView {
            if let problem {
                ContentUnavailableView("Can't Search", systemImage: "wifi.exclamationmark", description: Text(problem))
            } else if movies.isEmpty, !finished.isEmpty {
                ContentUnavailableView.search(text: finished)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: 48)], spacing: 56) {
                    ForEach(movies) { StoreCard(movie: $0) }
                }
                .padding(.vertical, 28)
            }
        }
        .scrollClipDisabled()
        .searchable(text: $query, prompt: "Movies to Request")
        .toolbar(.hidden, for: .tabBar)
        .task(id: query) { await search() }
    }

    private func search() async {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard text.count > 1 else {
            (movies, finished, problem) = ([], "", nil)
            return
        }
        guard text != finished else { return }
        // Waits for a pause in typing.
        try? await Task.sleep(for: .milliseconds(400))
        guard !Task.isCancelled else { return }
        do {
            let found = try await store.search(text)
            guard !Task.isCancelled else { return }
            (movies, finished, problem) = (found, text, nil)
        } catch is CancellationError {
        } catch {
            problem = SeerrMessage.text(for: error)
        }
    }
}
