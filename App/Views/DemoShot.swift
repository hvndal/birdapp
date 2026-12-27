#if DEBUG
import SwiftUI

/// Opens one screen with some birds already met, so the build job can take the store screenshots:
/// `-wildear.shot cards`. Debug builds only; nothing here ships.
enum DemoShot: String {
    case birds, cards, quiz, card, radio, map, unlock

    static let current = UserDefaults.standard.string(forKey: "wildear.shot").flatMap(DemoShot.init)

    var tab: String {
        switch self {
        case .map: "explore"
        case .radio: "radio"
        case .cards, .quiz: "play"
        case .birds, .card, .unlock: "habitats"
        }
    }

    /// Striking birds that have a name in every app language and a CC0 photo, so a store page
    /// needs no credit for them. The first leads the bird card, the second the flashcards.
    @MainActor static func birds(in library: Library) -> [SoundItem] {
        let names = ["Nycticorax nycticorax", "Recurvirostra avosetta", "Bombycilla garrulus",
                     "Asio flammeus", "Sitta canadensis", "Agelaius phoeniceus",
                     "Fringilla montifringilla", "Cuculus canorus", "Buteo jamaicensis",
                     "Prunella modularis", "Pycnonotus sinensis"]
        let birds = library.sounds(in: .birds)
        return names.compactMap { name in birds.first { $0.scientificName == name } }
    }
}

struct DemoShotView: View {
    let shot: DemoShot

    @EnvironmentObject private var library: Library
    @EnvironmentObject private var game: GameStore
    @EnvironmentObject private var purchases: PurchaseStore
    @State private var isSeeded = false

    var body: some View {
        Group {
            if isSeeded { screen } else { Color.nightTop }
        }
        .onAppear {
            DemoShot.birds(in: library).forEach { game.collect($0, celebrate: false) }
            isSeeded = true
        }
    }

    @ViewBuilder private var screen: some View {
        switch shot {
        case .map: MapScreen()
        case .radio: RadioScreen()
        case .birds: pushed { HabitatView(category: .birds) }
        case .cards: pushed { FlashcardsView() }
        case .quiz: pushed { QuizView() }
        case .card:
            pushed {
                if let bird = DemoShot.birds(in: library).first { CritterCardScreen(item: bird) }
            }
        case .unlock:
            PaywallView()
                .task {
                    try? await Task.sleep(for: .seconds(2))
                    purchases.unlocked = .init(productIDs: [ProductID.worldPass])
                }
        }
    }

    /// With the back button a real visit would have.
    private func pushed<Content: View>(@ViewBuilder _ content: @escaping () -> Content) -> some View {
        NavigationStack(path: .constant([1])) {
            Color.clear.navigationDestination(for: Int.self) { _ in content() }
        }
    }
}
#endif
