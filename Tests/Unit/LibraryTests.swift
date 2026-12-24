import Testing
@testable import JellyTV

struct LibraryTests {
    @Test func homeSplitsStartedAndNewMovies() async throws {
        let home = try await FakeJellyfinService(mode: .library).home()
        #expect(!home.continueWatching.isEmpty)
        #expect(home.continueWatching.allSatisfy { $0.progress != nil })
        #expect(home.recentlyAdded.allSatisfy { $0.progress == nil })
    }

    @Test func fakeModeIsOffUnlessRequested() {
        #expect(FakeJellyfinService.fromEnvironment([:]) == nil)
        #expect(FakeJellyfinService.fromEnvironment(["JELLYTV_FAKE": "nonsense"]) == nil)
        #expect(FakeJellyfinService.fromEnvironment(["JELLYTV_FAKE": "empty"])?.mode == .empty)
    }

    @Test @MainActor func offlineServerShowsFailure() async {
        let service = FakeJellyfinService(mode: .offline)
        let loader = Loader { try await service.home() }
        await loader.load()
        guard case .failed = loader.state else {
            Issue.record("Expected a failed state")
            return
        }
    }

    @Test func searchIgnoresCaseAndSurroundingSpaces() {
        let found = SearchView.matches(for: " FERRY ", in: FakeJellyfinService.library)
        #expect(found.map(\.title) == ["Night Ferry"])
    }

    @Test(arguments: [(45, "45 min"), (120, "2 hr"), (128, "2 hr 8 min")])
    func runtimeText(minutes: Int, expected: String) {
        let item = MediaItem(id: "1", title: "T", year: 2000, runtimeMinutes: minutes, overview: "")
        #expect(item.runtimeText == expected)
    }

    @Test func remainingTimeUsesProgress() {
        let item = MediaItem(id: "1", title: "T", year: 2000, runtimeMinutes: 100, overview: "", progress: 0.25)
        #expect(item.remainingText == "75 min left")
    }
}
