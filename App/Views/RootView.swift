import SwiftUI

/// The five tabs, plus the celebration that floats over everything when a new critter is collected.
struct RootView: View {
    private enum AppTab: String, Hashable { case explore, habitats, radio, play, book }

    @EnvironmentObject private var player: AudioPlayer
    @EnvironmentObject private var radio: RadioController
    @EnvironmentObject private var game: GameStore
    @EnvironmentObject private var purchases: PurchaseStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selection: AppTab = RootView.firstTab

    private static var firstTab: AppTab {
        #if DEBUG
        // The build job opens each tab to photograph it: -wildear.tab radio
        if let name = UserDefaults.standard.string(forKey: "wildear.tab"), let tab = AppTab(rawValue: name) {
            return tab
        }
        #endif
        return .explore
    }

    private var celebrating: SoundItem? {
        game.isCardSheetOpen ? nil : game.newlyCollected
    }

    /// Stops a single sound before the new tab appears, so it can't cut off the quiz's autoplay.
    /// The radio is meant to keep playing while you look around.
    private var tabSelection: Binding<AppTab> {
        Binding(get: { selection }, set: { tab in
            if tab != selection && !radio.isOnAir { player.stop() }
            selection = tab
        })
    }

    private var isShowingMessage: Binding<Bool> {
        Binding(get: { purchases.messageKey != nil }, set: { shown in
            if !shown { purchases.messageKey = nil }
        })
    }

    var body: some View {
        ZStack {
            tabs
                .accessibilityHidden(celebrating != nil)

            if let item = celebrating {
                CelebrationView(item: item) { game.newlyCollected = nil }
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: celebrating?.id)
        .alert(L("shell.alert.title"), isPresented: isShowingMessage, presenting: purchases.messageKey) { _ in
            Button(L("shell.alert.ok"), role: .cancel) {}
        } message: { key in
            Text(L(key))
        }
    }

    private var tabs: some View {
        TabView(selection: tabSelection) {
            MapScreen()
                .tabItem { Label(L("shell.tab.explore"), systemImage: "map.fill") }
                .tag(AppTab.explore)

            HomeView()
                .tabItem { Label(L("shell.tab.habitats"), systemImage: "leaf.fill") }
                .tag(AppTab.habitats)

            RadioScreen()
                .tabItem { Label(L("shell.tab.radio"), systemImage: "antenna.radiowaves.left.and.right") }
                .tag(AppTab.radio)

            PlayScreen()
                .tabItem { Label(L("shell.tab.play"), systemImage: "questionmark.bubble.fill") }
                .tag(AppTab.play)

            SoundBookView()
                .tabItem { Label(L("shell.tab.book"), systemImage: "book.fill") }
                .tag(AppTab.book)
        }
    }
}
