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

    /// Birds whose photos need no credit on a store page (CC0 or public domain), striking ones first.
    @MainActor static func birds(in library: Library) -> [SoundItem] {
        let free = library.sounds(in: .birds).filter {
            guard let license = $0.photo?.license else { return false }
            return $0.tier == .free && (license == "CC0" || license == "Public domain")
        }
        let favourites = ["Passerina ciris", "Aegolius acadicus", "Nestor notabilis"]
        let first = favourites.compactMap { name in free.first { $0.scientificName == name } }
        return first + free.filter { !first.contains($0) }.prefix(24)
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
