import Foundation

/// Decides when to ask for an App Store rating: only after real wins (a new critter, a right answer),
/// at most once for each version of the app, and further apart each time.
struct ReviewPrompt: Codable, Equatable, Sendable {
    static let firstAfter = 4
    static let gap = 12

    private(set) var wins = 0
    private(set) var nextAt = ReviewPrompt.firstAfter
    private(set) var askedVersion: String?

    mutating func won() { wins += 1 }

    /// Returns true, and remembers that it did, when it is time to ask.
    mutating func takePrompt(version: String) -> Bool {
        guard wins >= nextAt, askedVersion != version else { return false }
        askedVersion = version
        nextAt = wins + Self.gap
        return true
    }
}
