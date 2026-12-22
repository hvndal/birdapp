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
    @StateObject private var soundBook = SoundBookStore()
    @AppStorage("hasOnboarded") private var hasOnboarded = false

    init() { Fonts.register() }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(library)
                .environmentObject(player)
                .environmentObject(soundBook)
                .font(.cozy())
                .tint(Color.terracotta)
                .onAppear {
                    player.onFinished = { [weak soundBook] item in soundBook?.finishedListening(to: item) }
                }
                .fullScreenCover(isPresented: Binding(get: { !hasOnboarded }, set: { hasOnboarded = !$0 })) {
                    OnboardingView { hasOnboarded = true }
                }
        }
    }
}
