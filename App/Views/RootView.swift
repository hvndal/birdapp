import SwiftUI

/// The three tabs, plus the celebration that floats over everything when a new critter is collected.
struct RootView: View {
    private enum Tab: Hashable { case habitats, soundBook, play }

    @EnvironmentObject private var library: Library
    @EnvironmentObject private var player: AudioPlayer
    @EnvironmentObject private var soundBook: SoundBookStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selection: Tab = .habitats

    private var celebrating: SoundItem? {
        soundBook.isCardSheetOpen ? nil : soundBook.newlyCollected
    }

    /// Stops the sound before the new tab appears, so it can't cut off the quiz's autoplay.
    private var tabSelection: Binding<Tab> {
        Binding(get: { selection }, set: { tab in
            if tab != selection { player.stop() }
            selection = tab
        })
    }

    var body: some View {
        ZStack {
            TabView(selection: tabSelection) {
                HomeView()
                    .tabItem { Label("Habitats", systemImage: "leaf.fill") }
                    .tag(Tab.habitats)

                SoundBookView()
                    .tabItem { Label("Sound Book", systemImage: "book.fill") }
                    .tag(Tab.soundBook)

                NavigationStack {
                    QuizView(pool: library.sounds)
                }
                .tabItem { Label("Play", systemImage: "questionmark.bubble.fill") }
                .tag(Tab.play)
            }
            .accessibilityHidden(celebrating != nil)

            if let item = celebrating {
                CelebrationView(item: item) { soundBook.newlyCollected = nil }
                    .accessibilityAddTraits(.isModal)
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: celebrating?.id)
    }
}
