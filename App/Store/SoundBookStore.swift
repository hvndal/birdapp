import SwiftUI

/// Saves the collection on the device. Nothing leaves the phone.
@MainActor
final class SoundBookStore: ObservableObject {
    @Published private(set) var book: SoundBook
    /// Set when a new critter is collected so the UI can celebrate, then cleared.
    @Published var newlyCollected: SoundItem?
    /// While a card sheet is open it shows the celebration itself, so the root view must not.
    @Published var isCardSheetOpen = false

    private let defaults: UserDefaults
    private let key = "soundbook.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: key),
           let saved = try? JSONDecoder().decode(SoundBook.self, from: data) {
            book = saved
        } else {
            book = SoundBook()
        }
    }

    func finishedListening(to item: SoundItem) {
        if book.finishedListening(to: item.id) { newlyCollected = item }
        save()
    }

    func guessedRight(_ item: SoundItem) {
        book.guessedRight(item.id)
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(book) { defaults.set(data, forKey: key) }
    }
}
