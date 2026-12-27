import SwiftUI

/// The player's saved game. Nothing leaves the phone.
@MainActor
final class GameStore: ObservableObject {
    @Published private(set) var state: PlayerState
    /// Set when a new critter is collected so the UI can celebrate, then cleared.
    @Published var newlyCollected: SoundItem?
    /// While a card sheet is open it shows the celebration itself, so the root view must not.
    @Published var isCardSheetOpen = false

    private let defaults: UserDefaults
    private let key = "wildear.state.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: key),
           let saved = try? JSONDecoder().decode(PlayerState.self, from: data) {
            state = saved
        } else {
            state = PlayerState()
        }
    }

    var book: SoundBook { state.book }
    var wallet: Wallet { state.wallet }
    var exploration: Exploration { state.exploration }
    var deck: FlashDeck { state.deck }
    var mixes: [Mix] { state.mixes }

    /// `celebrate` is false for passive listening such as the radio.
    func collect(_ item: SoundItem, celebrate: Bool = true) {
        if state.collect(item.id), celebrate { newlyCollected = item }
        save()
    }

    func guessedRight(_ item: SoundItem) {
        state.answeredRight(item.id)
        save()
    }

    func answerCard(_ item: SoundItem, knew: Bool) {
        state.deck.answer(item.id, knew: knew)
        save()
    }

    /// Spends a Fog Lantern to light a country. False if it is already clear or there is none left.
    @discardableResult
    func lightCountry(_ code: String) -> Bool {
        guard state.lightCountry(code) else { return false }
        save()
        return true
    }

    func setHomeCountry(_ code: String?) {
        state.exploration.homeCountry = code
        save()
    }

    func useHint() -> Bool {
        guard state.wallet.spendHint() else { return false }
        save()
        return true
    }

    /// Returns false only if the purchase was not a consumable or was already added.
    @discardableResult
    func credit(productID: String, transactionID: String) -> Bool {
        guard state.wallet.credit(productID: productID, transactionID: transactionID) else { return false }
        save()
        return true
    }

    func saveMix(_ mix: Mix) {
        if let index = state.mixes.firstIndex(where: { $0.id == mix.id }) { state.mixes[index] = mix }
        else { state.mixes.append(mix) }
        save()
    }

    func deleteMix(_ id: UUID) {
        state.mixes.removeAll { $0.id == id }
        save()
    }

    /// Undoes a delete, putting the mix back in its old place.
    func restoreMix(_ mix: Mix, at index: Int) {
        guard !state.mixes.contains(where: { $0.id == mix.id }) else { return }
        state.mixes.insert(mix, at: min(max(index, 0), state.mixes.count))
        save()
    }

    /// True when now is a good moment to ask for a rating. Asking is recorded.
    func takeReviewPrompt() -> Bool {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        guard state.reviews.takePrompt(version: version) else { return false }
        save()
        return true
    }

    private func save() {
        if let data = try? JSONEncoder().encode(state) { defaults.set(data, forKey: key) }
    }
}
