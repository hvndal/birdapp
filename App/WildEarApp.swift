import SwiftUI

/// Everything shipped with the app: the sounds and the map.
@MainActor
final class Library: ObservableObject {
    let sounds: [SoundItem]
    let map: WorldMap
    let regions: [Region]
    /// Keyed by country code.
    let stories: [String: CountryStory]
    private let byID: [String: SoundItem]
    private let byCategory: [SoundCategory: [SoundItem]]
    private let byCountry: [String: [SoundItem]]

    init(sounds: [SoundItem] = CatalogLoader.load(), map: WorldMap = .load(), regions: [Region] = Regions.load()) {
        self.sounds = sounds
        self.map = map
        self.regions = regions
        stories = CountryStory.load()
        byID = Dictionary(sounds.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        byCategory = Dictionary(grouping: sounds, by: \.category)
        byCountry = Dictionary(grouping: sounds.filter { $0.country != nil }, by: { $0.country! })
    }

    func sound(id: String) -> SoundItem? { byID[id] }
    func sounds(in category: SoundCategory) -> [SoundItem] { byCategory[category] ?? [] }
    func sounds(inCountry code: String) -> [SoundItem] { byCountry[code] ?? [] }
    func sounds(on continent: Continent) -> [SoundItem] { sounds.filter { $0.continent == continent } }

    /// The critter's name in the app's language.
    func name(_ item: SoundItem) -> String {
        item.displayName(language: Bundle.main.preferredLocalizations.first ?? "en")
    }
}

@main
struct WildEarApp: App {
    @StateObject private var library = Library()
    @StateObject private var player: AudioPlayer
    @StateObject private var radio: RadioController
    @StateObject private var mixer = MixPlayer()
    @StateObject private var game = GameStore()
    @StateObject private var purchases = PurchaseStore()
    @AppStorage("hasOnboarded") private var hasOnboarded = false

    init() {
        Fonts.register()
        GameChrome.apply()
        let player = AudioPlayer()
        _player = StateObject(wrappedValue: player)
        _radio = StateObject(wrappedValue: RadioController(player: player))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(library)
                .environmentObject(player)
                .environmentObject(radio)
                .environmentObject(mixer)
                .environmentObject(game)
                .environmentObject(purchases)
                .font(.cozy())
                .tint(Color.sunrise)
                .gameScreen()
                .onAppear(perform: wire)
                .fullScreenCover(isPresented: Binding(get: { !hasOnboarded }, set: { hasOnboarded = !$0 })) {
                    OnboardingView { hasOnboarded = true }
                        .environmentObject(library)
                        .environmentObject(game)
                        .font(.cozy())
                        .tint(Color.sunrise)
                        .gameScreen()
                }
        }
    }

    /// Connects the services to each other once the views exist.
    private func wire() {
        UISound.isHushed = { [weak player, weak mixer] in
            player?.isPlaying == true || mixer?.isPlaying == true
        }
        player.onCollect = { [weak game] item, celebrate in game?.collect(item, celebrate: celebrate) }
        player.willPlay = { [weak mixer] in mixer?.pause() }
        mixer.willPlay = { [weak player] in player?.stop() }
        purchases.onConsumable = { [weak game] product, transaction in
            game?.credit(productID: product, transactionID: transaction)
        }
        purchases.start()
    }
}
