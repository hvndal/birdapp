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
    @State private var expandedID: String?
    #if DEBUG
    @State private var sort = DemoShot.current == .birds ? HabitatSort.met : .playable
    #else
    @State private var sort = HabitatSort.playable
    #endif
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var sortPill

    private var loadFailed: Bool { player.failed && player.current?.category == category }

    /// Voices you can hear come first, locked ones after. The order holds still while you listen.
    private var items: [SoundItem] {
        let all: [SoundItem] = library.sounds(in: category)
        let open = all.filter { purchases.entitlements.isUnlocked($0) }
        let locked = all.filter { !purchases.entitlements.isUnlocked($0) }
        switch sort {
        case .playable:
            return open + locked
        case .name:
            // Critters not met yet keep their secret, so they stay after the named ones.
            let met = all.filter { game.book.has($0.id) }
                .sorted { library.name($0).localizedStandardCompare(library.name($1)) == .orderedAscending }
            return met + (open + locked).filter { !game.book.has($0.id) }
        case .met:
            let met = all.filter { game.book.has($0.id) }
            return met + (open + locked).filter { !game.book.has($0.id) }
        }
    }

    private var sortChips: some View {
        HStack(spacing: 4) {
            ForEach(HabitatSort.allCases) { choice in
                let isOn = sort == choice
                Button {
                    withAnimation(reduceMotion ? nil : .move) { sort = choice }
                } label: {
                    Text(choice.title)
                        .font(.cozy(14, relativeTo: .subheadline).weight(.bold))
                        .foregroundStyle(isOn ? Color.plum : Color.onSky)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background {
                            if isOn {
                                Capsule().fill(Color.sunrise).matchedGeometryEffect(id: "sort", in: sortPill)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.game)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Color.white.opacity(0.08), in: Capsule())
        .sensoryFeedback(.selection, trigger: sort)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(L("motion.sort"))
    }

    var body: some View {
        let residents = items
        ScrollView {
            LazyVStack(spacing: 12) {
                header

                if residents.isEmpty {
                    emptyState
                } else {
                    sortChips
                    ForEach(residents) { item in
                        row(for: item)
                            .riseOnScroll()
                    }
                }
            }
            .padding()
        }
        .nightSky()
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
                          isExpanded: expandedID == item.id,
                          toggle: {
                              withAnimation(reduceMotion ? nil : .move) {
                                  expandedID = expandedID == item.id ? nil : item.id
                              }
                          },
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

private enum HabitatSort: String, CaseIterable, Identifiable {
    case playable, name, met

    var id: String { rawValue }

    var title: String {
        switch self {
        case .playable: L("motion.sort.default")
        case .name: L("motion.sort.name")
        case .met: L("motion.sort.met")
        }
    }
}

private struct HabitatRow: View {
    let item: SoundItem
    let name: String
    let level: FriendLevel
    let isLocked: Bool
    let isExpanded: Bool
    let toggle: () -> Void
    let open: () -> Void
    let unlock: () -> Void

    @EnvironmentObject private var player: AudioPlayer

    private var isPlaying: Bool { player.current?.id == item.id && player.isPlaying }

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                if isLocked {
                    lockedButton
                } else {
                    cardButton
                    playButton
                }
            }
            if isExpanded && !isLocked {
                details
                    .transition(.opacity.combined(with: .scale(scale: 0.92, anchor: .top)))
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
        .buttonStyle(.game)
        .accessibilityLabel(L("shell.locked.a11y", name))
        .accessibilityHint(L("shell.locked.hint"))
    }

    /// What the card grows to show: a big picture, where it was recorded and the way to its full card.
    private var details: some View {
        VStack(spacing: 8) {
            Color.clear
                .frame(height: 180)
                .overlay {
                    CritterPhoto(item: item, revealed: level != .unmet)
                        .allowsHitTesting(false)
                }
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .spotlight(radius: 16)
            if let place = item.country.map({ countryName($0) }) ?? item.continent?.title {
                Label(place, systemImage: "mappin.and.ellipse")
                    .font(.cozy(15, relativeTo: .subheadline))
                    .foregroundStyle(Color.ink)
            }
            Button(action: open) {
                Text(L("radio.openCard"))
                    .font(.cozy(16, relativeTo: .headline).weight(.bold))
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .gameFace(in: Capsule())
            }
            .buttonStyle(.game)
        }
    }

    private var cardButton: some View {
        Button(action: toggle) {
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
        .buttonStyle(.game)
        .accessibilityLabel(L("shell.row.a11y", name, level.title))
        .accessibilityAddTraits(isExpanded ? .isSelected : [])
    }

    private var playButton: some View {
        Button {
            // A failed player can't resume, so start over.
            if player.failed && player.current?.id == item.id { player.play(item) }
            else { player.toggle(item) }
        } label: {
            Image(systemName: isPlaying ? "pause.circle.fill" : "play.circle.fill")
                .contentTransition(.symbolEffect(.replace))
                .font(.system(size: 42))
                .foregroundStyle(Color.paper, item.category.foreground)
                .frame(minWidth: 48, minHeight: 48)
        }
        .buttonStyle(.game)
        .soundRipples(item.id)
        .accessibilityLabel(isPlaying ? L("shell.pause.a11y", name) : L("shell.play.a11y", name))
        .sensoryFeedback(.selection, trigger: isPlaying)
    }
}
