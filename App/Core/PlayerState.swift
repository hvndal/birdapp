import Foundation

/// Everything the game saves, in one value. It never leaves the device.
struct PlayerState: Codable, Equatable, Sendable {
    var book = SoundBook()
    var exploration = Exploration()
    var wallet = Wallet()
    var deck = FlashDeck()
    var mixes: [Mix] = []
    var reviews = ReviewPrompt()

    init() {}

    private enum Key: String, CodingKey { case book, exploration, wallet, deck, mixes, reviews }

    // Field by field, so adding one later never wipes a player's collection.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        book = (try? c.decode(SoundBook.self, forKey: .book)) ?? SoundBook()
        exploration = (try? c.decode(Exploration.self, forKey: .exploration)) ?? Exploration()
        wallet = (try? c.decode(Wallet.self, forKey: .wallet)) ?? Wallet()
        deck = (try? c.decode(FlashDeck.self, forKey: .deck)) ?? FlashDeck()
        mixes = (try? c.decode([Mix].self, forKey: .mixes)) ?? []
        reviews = (try? c.decode(ReviewPrompt.self, forKey: .reviews)) ?? ReviewPrompt()
    }

    /// Returns true when the critter is new.
    mutating func collect(_ id: String, on date: Date = Date()) -> Bool {
        let isNew = book.finishedListening(to: id, on: date)
        if isNew {
            wallet.earnedNewCritter()
            reviews.won()
        }
        return isNew
    }

    mutating func answeredRight(_ id: String) {
        book.guessedRight(id)
        wallet.earnedRightAnswer()
        reviews.won()
    }

    /// Lights a foggy country with a Fog Lantern. No lantern is spent on a clear one.
    mutating func lightCountry(_ code: String) -> Bool {
        guard !exploration.isCleared(code), wallet.spendLantern() else { return false }
        exploration.light(code)
        return true
    }
}
