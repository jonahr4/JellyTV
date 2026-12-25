/// A movie with what the Home rows need to know about it.
struct LibraryMovie: Sendable {
    let item: MediaItem
    var genres: [String] = []
    /// Finished or started.
    var isWatched = false
    /// Out of 10. Zero when nobody rated it.
    var rating = 0.0
}

struct HomeRow: Equatable, Sendable, Identifiable {
    enum Kind: Sendable {
        case suggestion, genre
    }

    let title: String
    let kind: Kind
    let items: [MediaItem]
    var id: String { title }
}

/// Decides which rows go under Continue Watching and Recently Added.
enum HomeRows {
    static let smallestRow = 4
    static let largestRow = 20
    static let mostRows = 9

    /// `suggestions` come first, mixed with the genres watched most. Then come the largest other genres.
    static func build(suggestions: [HomeRow], movies: [LibraryMovie]) -> [HomeRow] {
        let genres = genreRows(movies)
        var waiting = interleave(suggestions, genres)
        var rows: [HomeRow] = []
        while !waiting.isEmpty, rows.count < mostRows {
            let row = waiting.removeFirst()
            // The same movies in two rows in a row make a library feel small.
            let nearby = Set(rows.last?.items.map(\.id) ?? [])
            let items = row.items.filter { !nearby.contains($0.id) }
            guard items.count >= smallestRow, !rows.contains(where: { $0.title == row.title }) else { continue }
            rows.append(HomeRow(title: row.title, kind: row.kind, items: Array(items.prefix(largestRow))))
        }
        return rows
    }

    private static func interleave(_ first: [HomeRow], _ second: [HomeRow]) -> [HomeRow] {
        (0..<max(first.count, second.count)).flatMap { index in
            [first, second].compactMap { $0.indices.contains(index) ? $0[index] : nil }
        }
    }

    /// Unwatched and well-rated movies lead each row.
    private static func genreRows(_ movies: [LibraryMovie]) -> [HomeRow] {
        var byGenre: [String: [LibraryMovie]] = [:]
        for movie in movies {
            for genre in Set(movie.genres) { byGenre[genre, default: []].append(movie) }
        }
        let watched = byGenre.mapValues { $0.count(where: \.isWatched) }
        let order = byGenre.keys.sorted { a, b in
            (watched[a]!, byGenre[a]!.count, b) > (watched[b]!, byGenre[b]!.count, a)
        }
        return order.map { genre in
            let best = byGenre[genre]!.sorted { a, b in
                (a.isWatched ? 0 : 1, a.rating, b.item.title) > (b.isWatched ? 0 : 1, b.rating, a.item.title)
            }
            return HomeRow(title: genre, kind: .genre, items: best.map(\.item))
        }
    }
}
