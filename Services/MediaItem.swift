import Foundation

struct MediaItem: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let year: Int
    let runtimeMinutes: Int
    let overview: String
    /// Fraction watched, from 0 to 1. Nil when playback hasn't started.
    var progress: Double?

    var runtimeText: String {
        let (hours, minutes) = runtimeMinutes.quotientAndRemainder(dividingBy: 60)
        if hours == 0 { return "\(minutes) min" }
        return minutes == 0 ? "\(hours) hr" : "\(hours) hr \(minutes) min"
    }

    var remainingText: String? {
        guard let progress else { return nil }
        return "\(Int((Double(runtimeMinutes) * (1 - progress)).rounded())) min left"
    }
}

struct HomeContent: Equatable, Sendable {
    var continueWatching: [MediaItem]
    var recentlyAdded: [MediaItem]

    var isEmpty: Bool { continueWatching.isEmpty && recentlyAdded.isEmpty }
}
