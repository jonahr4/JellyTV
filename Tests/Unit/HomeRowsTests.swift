import Testing
@testable import JellyTV

struct HomeRowsTests {
    private func movie(_ id: String, _ genres: [String], watched: Bool = false, rating: Double = 5) -> LibraryMovie {
        let item = MediaItem(id: id, title: id, year: nil, runtimeMinutes: nil, overview: "")
        return LibraryMovie(item: item, genres: genres, isWatched: watched, rating: rating)
    }

    private func many(_ name: String, _ count: Int, _ genres: [String]) -> [LibraryMovie] {
        (0..<count).map { movie("\(name)\($0)", genres) }
    }

    @Test func watchedGenresComeFirst() {
        let movies = many("d", 9, ["Drama"]) + many("w", 5, ["Western"]) + [movie("seen", ["Western"], watched: true)]
        #expect(HomeRows.build(suggestions: [], movies: movies).map(\.title) == ["Western", "Drama"])
    }

    @Test func unwatchedAndWellRatedMoviesLead() {
        let movies = many("a", 4, ["Drama"]) + [movie("best", ["Drama"], rating: 9), movie("seen", ["Drama"], watched: true, rating: 10)]
        let row = HomeRows.build(suggestions: [], movies: movies)[0]
        #expect(row.items.first?.id == "best")
        #expect(row.items.last?.id == "seen")
    }

    @Test func suggestionsMixWithGenresAndNearbyRowsDontRepeat() {
        let drama = many("d", 8, ["Drama"])
        let suggested = HomeRow(title: "Because You Watched X", kind: .suggestion, items: drama.prefix(5).map(\.item))
        let rows = HomeRows.build(suggestions: [suggested], movies: drama + many("c", 6, ["Comedy"]))
        // Drama has only three movies left after the row above it.
        #expect(rows.map(\.title) == ["Because You Watched X", "Comedy"])
    }

    @Test func smallRowsAreLeftOutAndHomeStaysShort() {
        #expect(HomeRows.build(suggestions: [], movies: many("a", 3, ["Drama"])).isEmpty)
        let movies = (0..<15).flatMap { many("g\($0)-", 6, ["Genre \($0)"]) }
        #expect(HomeRows.build(suggestions: [], movies: movies).count == HomeRows.mostRows)
    }

    @Test func aNewUserStillGetsRows() {
        #expect(HomeRows.build(suggestions: [], movies: many("a", 6, ["Drama"])).map(\.title) == ["Drama"])
    }
}
