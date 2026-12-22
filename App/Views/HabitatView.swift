import SwiftUI

/// Everyone who lives in one habitat. Tap a row for the critter's card, or the round button to listen.
struct HabitatView: View {
    let category: SoundCategory

    @EnvironmentObject private var library: Library
    @EnvironmentObject private var player: AudioPlayer
    @EnvironmentObject private var radio: RadioController
    @EnvironmentObject private var game: GameStore
    @EnvironmentObject private var purchases: PurchaseStore
    @State private var selected: SoundItem?
    @State private var lockedItem: SoundItem?

    private var loadFailed: Bool { player.failed && player.current?.category == category }

    /// Voices you can hear come first, locked ones after. The order holds still while you listen.
    private var items: [SoundItem] {
        let all: [SoundItem] = library.sounds(in: category)
        let open = all.filter { purchases.entitlements.isUnlocked($0) }
        let locked = all.filter { !purchases.entitlements.isUnlocked($0) }
        return open + locked
    }

    var body: some View {
        let residents = items
        ScrollView {
            LazyVStack(spacing: 12) {
                header

                if residents.isEmpty {
                    emptyState
                } else {
                    ForEach(residents) { item in
                        row(for: item)
                    }
                }
            }
            .padding()
        }
        .background(Color.cream.ignoresSafeArea())
        .navigationTitle(category.habitat)
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $selected) { CritterCardScreen(item: $0) }
        .sheet(item: $lockedItem) { item in
            PaywallView(continent: item.continent)
        }
        .safeAreaInset(edge: .bottom) {
            if loadFailed {
                Text(L("shell.habitat.failed"))
                    .font(.cozy(15, relativeTo: .footnote))
                    .foregroundStyle(Color.ink)
                    .padding(14)
                    .paperCard(radius: 18)
                    .padding(.horizontal)
                    .padding(.bottom, 8)
            }
        }
        .onChange(of: loadFailed) { _, failed in
            if failed {
                UIAccessibility.post(notification: .announcement, argument: L("shell.habitat.failed"))
            }
        }
        .onDisappear {
            // Opening a critter's card keeps the sound going; leaving the habitat stops it.
            // The radio carries on.
            if selected == nil, !radio.isOnAir, player.current?.category == category { player.stop() }
        }
    }

    private func row(for item: SoundItem) -> some View {
        let level: FriendLevel = game.book.level(for: item.id)
        let name: String = level == .unmet ? L("shell.mystery") : library.name(item)
        return HabitatRow(item: item,
                          name: name,
                          level: level,
                          isLocked: !purchases.entitlements.isUnlocked(item),
                          open: { selected = item },
                          unlock: { lockedItem = item })
    }

    private var header: some View {
        VStack(spacing: 0) {
            HabitatArt(category: category)
                .frame(height: 180)
                .frame(maxWidth: .infinity)
                .clipped()
                .accessibilityHidden(true)
            VStack(spacing: 4) {
                Text(category.habitat)
                    .font(.display(30, relativeTo: .largeTitle))
                    .accessibilityAddTraits(.isHeader)
                Text(L("shell.habitat.subtitle", category.title, category.tagline))
                    .font(.cozy(15, relativeTo: .subheadline))
            }
            .multilineTextAlignment(.center)
            .foregroundStyle(Color.ink)
            .padding(14)
            .frame(maxWidth: .infinity)
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .paperCard()
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            PipView(mood: .sleepy, size: 130)
            Text(L("shell.habitat.empty.title", category.habitat))
                .font(.display(22, relativeTo: .title2))
            Text(L("shell.habitat.empty.text"))
                .font(.cozy(16))
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(Color.ink)
        .padding(24)
        .frame(maxWidth: .infinity)
        .paperCard()
    }
}

private struct HabitatRow: View {
    let item: SoundItem
    let name: String
    let level: FriendLevel
    let isLocked: Bool
    let open: () -> Void
    let unlock: () -> Void

    @EnvironmentObject private var player: AudioPlayer

    private var isPlaying: Bool { player.current?.id == item.id && player.isPlaying }

    var body: some View {
        HStack(spacing: 12) {
            if isLocked {
                lockedButton
            } else {
                cardButton
                playButton
            }
        }
        .padding(14)
        .paperCard(radius: 20)
    }

    private var thumbnail: some View {
        CritterPhoto(item: item, revealed: level != .unmet)
            .frame(width: 52, height: 52)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var lockedButton: some View {
        Button(action: unlock) {
            HStack(spacing: 12) {
                thumbnail
                VStack(alignment: .leading, spacing: 4) {
                    Text(name)
                        .font(.display(19, relativeTo: .headline))
                    LockedBadge()
                }
                .multilineTextAlignment(.leading)
                .foregroundStyle(Color.ink)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L("shell.locked.a11y", name))
        .accessibilityHint(L("shell.locked.hint"))
    }

    private var cardButton: some View {
        Button(action: open) {
            HStack(spacing: 12) {
                thumbnail
                VStack(alignment: .leading, spacing: 4) {
                    Text(name)
                        .font(.display(19, relativeTo: .headline))
                    Text(level.title)
                        .font(.cozy(14, relativeTo: .footnote))
                }
                .multilineTextAlignment(.leading)
                .foregroundStyle(Color.ink)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L("shell.row.a11y", name, level.title))
        .accessibilityHint(L("shell.card.hint"))
    }

    private var playButton: some View {
        Button {
            // A failed player can't resume, so start over.
            if player.failed && player.current?.id == item.id { player.play(item) }
            else { player.toggle(item) }
        } label: {
            Image(systemName: isPlaying ? "pause.circle.fill" : "play.circle.fill")
                .font(.system(size: 42))
                .foregroundStyle(Color.paper, item.category.foreground)
                .frame(minWidth: 48, minHeight: 48)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isPlaying ? L("shell.pause.a11y", name) : L("shell.play.a11y", name))
        .sensoryFeedback(.selection, trigger: isPlaying)
    }
}
