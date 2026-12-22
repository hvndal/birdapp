import SwiftUI

@MainActor
final class Library: ObservableObject {
    let sounds: [SoundItem]

    init(sounds: [SoundItem] = CatalogLoader.load()) {
        self.sounds = sounds
    }

    func sounds(in category: SoundCategory) -> [SoundItem] {
        sounds.filter { $0.category == category }
    }
}

@main
struct WildEarApp: App {
    @StateObject private var library = Library()
    @StateObject private var player = AudioPlayer()

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(library)
                .environmentObject(player)
        }
    }
}
