import Foundation

struct FlashCard: Codable, Equatable, Sendable {
    var box: Int
    var due: Date
}

/// Spaced repetition: cards you know come back later, cards you miss come back soon.
struct FlashDeck: Codable, Equatable, Sendable {
    static let sessionSize = 10
    static let intervals: [TimeInterval] = [600, 86_400, 3 * 86_400, 7 * 86_400, 21 * 86_400]

    private(set) var cards: [String: FlashCard] = [:]

    mutating func answer(_ id: String, knew: Bool, now: Date = Date()) {
        let box = knew ? min((cards[id]?.box ?? 0) + 1, Self.intervals.count - 1) : 0
        cards[id] = FlashCard(box: box, due: now.addingTimeInterval(knew ? Self.intervals[box] : 60))
    }

    /// Due cards first (weakest first), then ones never seen.
    func session(from sounds: [SoundItem], now: Date = Date(), limit: Int = sessionSize) -> [SoundItem] {
        let due = sounds.filter { cards[$0.id].map { $0.due <= now } ?? false }
            .sorted { (cards[$0.id]!.box, cards[$0.id]!.due, $0.id) < (cards[$1.id]!.box, cards[$1.id]!.due, $1.id) }
        let fresh = sounds.filter { cards[$0.id] == nil }.shuffled()
        return Array((due + fresh).prefix(limit))
    }
}
