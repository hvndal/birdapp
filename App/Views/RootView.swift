import StoreKit
import SwiftUI

/// The five tabs, plus the celebration that floats over everything when a new critter is collected.
struct RootView: View {
    private enum AppTab: String, Hashable { case explore, habitats, radio, play, book }

    @EnvironmentObject private var player: AudioPlayer
    @EnvironmentObject private var radio: RadioController
    @EnvironmentObject private var game: GameStore
    @EnvironmentObject private var purchases: PurchaseStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.requestReview) private var requestReview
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
            VStack(spacing: 0) {
                tabs
                GameTabBar(tabs: Self.bar, selected: selection.rawValue) { id in
                    if let tab = AppTab(rawValue: id) { tabSelection.wrappedValue = tab }
                }
            }
            #if DEBUG
            .overlay {
                if let shot = DemoShot.current {
                    VStack(spacing: 0) {
                        DemoShotView(shot: shot)
                        GameTabBar(tabs: Self.bar, selected: shot.tab) { _ in }
                    }
                    .background(Color.nightTop.ignoresSafeArea())
                }
            }
            #endif
            .ignoresSafeArea(.keyboard)
            .accessibilityHidden(celebrating != nil)

            if let item = celebrating {
                CelebrationView(item: item) {
                    game.newlyCollected = nil
                    askForRating()
                }
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: celebrating?.id)
        .unlockMoment()
        .onOpenURL { url in
            // The tab names match the link names.
            if let link = DeepLink(url: url), let tab = AppTab(rawValue: link.rawValue) {
                tabSelection.wrappedValue = tab
            }
        }
        .alert(L("shell.alert.title"), isPresented: isShowingMessage, presenting: purchases.messageKey) { _ in
            Button(L("shell.alert.ok"), role: .cancel) {}
        } message: { key in
            Text(L(key))
        }
    }

    private static var bar: [GameTab] {
        [GameTab(id: AppTab.explore.rawValue, title: L("shell.tab.explore"), symbol: "map.fill"),
         GameTab(id: AppTab.habitats.rawValue, title: L("shell.tab.habitats"), symbol: "leaf.fill"),
         GameTab(id: AppTab.radio.rawValue, title: L("shell.tab.radio"), symbol: "antenna.radiowaves.left.and.right"),
         GameTab(id: AppTab.play.rawValue, title: L("shell.tab.play"), symbol: "questionmark.bubble.fill"),
         GameTab(id: AppTab.book.rawValue, title: L("shell.tab.book"), symbol: "book.fill")]
    }

    /// Asked only after a new critter has been celebrated, never during the introduction or a purchase.
    private func askForRating() {
        guard game.takeReviewPrompt() else { return }
        Task {
            try? await Task.sleep(for: .seconds(1))
            requestReview()
        }
    }

    private var tabs: some View {
        TabView(selection: tabSelection) {
            MapScreen()
                .toolbar(.hidden, for: .tabBar)
                .tag(AppTab.explore)

            HomeView()
                .toolbar(.hidden, for: .tabBar)
                .tag(AppTab.habitats)

            RadioScreen()
                .toolbar(.hidden, for: .tabBar)
                .tag(AppTab.radio)

            PlayScreen()
                .toolbar(.hidden, for: .tabBar)
                .tag(AppTab.play)

            SoundBookView()
                .toolbar(.hidden, for: .tabBar)
                .tag(AppTab.book)
        }
    }
}
