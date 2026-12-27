import SwiftUI

/// Overall progress, a passport of stamps, and every habitat's voices, met or still a mystery.
struct SoundBookView: View {
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var game: GameStore
    @EnvironmentObject private var purchases: PurchaseStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selected: SoundItem?
    @State private var lockedSelection: SoundItem?
    @State private var expanded: Set<SoundCategory> = []
    @ScaledMetric(relativeTo: .body) private var tileWidth: CGFloat = 100
    @ScaledMetric(relativeTo: .body) private var stampWidth: CGFloat = 96
    @ScaledMetric(relativeTo: .title) private var ringSize: CGFloat = 130

    var body: some View {
        NavigationStack {
            ScrollView {
                content
            }
            .nightSky()
            .navigationTitle(L("collect.book.title"))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        SettingsView()
                    } label: {
                        Image(systemName: "gearshape.fill")
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .accessibilityLabel(L("collect.book.settings"))
                }
            }
            .sheet(item: $lockedSelection) { item in
                PaywallView(continent: item.continent)
            }
        }
        .sheet(item: $selected, onDismiss: { game.isCardSheetOpen = false }) { item in
            BookCardSheet(item: item) { selected = nil }
        }
    }

    @ViewBuilder
    private var content: some View {
        if library.sounds.isEmpty {
            emptyState(title: L("collect.book.empty.title"), message: L("collect.book.empty.message"))
        } else {
            LazyVStack(spacing: 20) {
                overall
                if game.book.progress(in: library.sounds).collected == 0 {
                    emptyState(title: L("collect.book.first.title"), message: L("collect.book.first.message"))
                }
                passport
                habitats
            }
            .padding()
        }
    }

    private var overall: some View {
        let progress = game.book.progress(in: library.sounds)
        let value = progress.total > 0 ? Double(progress.collected) / Double(progress.total) : 0
        return VStack(spacing: 10) {
            ZStack {
                ProgressRing(value: value, color: Color.terracotta, lineWidth: 12)
                CountUp(value: progress.collected) { "\($0)/\(progress.total)" }
                    .font(.display(28))
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .padding(20)
            }
            .frame(width: ringSize, height: ringSize)
            Text(L("collect.book.voicesCollected"))
                .font(.cozy())
        }
        .frame(maxWidth: .infinity)
        .padding()
        .paperCard()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("collect.book.overall", progress.collected, progress.total))
    }

    private func emptyState(title: String, message: String) -> some View {
        VStack(spacing: 10) {
            PipView(mood: .sleepy, size: 110)
                .accessibilityHidden(true)
            Text(title)
                .font(.display(22, relativeTo: .title2))
                .multilineTextAlignment(.center)
            Text(message)
                .font(.cozy())
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Passport

    private var passport: some View {
        let continents: [PassportStamp] = Passport.continents(sounds: library.sounds, book: game.book)
        let countries: [PassportStamp] = Passport.countries(sounds: library.sounds, book: game.book)
        let columns = [GridItem(.adaptive(minimum: stampWidth), spacing: 12, alignment: .top)]
        return VStack(alignment: .leading, spacing: 12) {
            Text(L("collect.passport.title"))
                .font(.display(24, relativeTo: .title2))
                .accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(continents) { stamp in
                    continentStamp(stamp)
                }
            }
            Text(L("collect.passport.countries"))
                .font(.display(18, relativeTo: .headline))
                .accessibilityAddTraits(.isHeader)
            if countries.isEmpty {
                Text(L("collect.passport.noCountries"))
                    .font(.cozy(15, relativeTo: .subheadline))
            } else {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(countries) { stamp in
                        countryStamp(stamp)
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .paperCard()
    }

    private func continentStamp(_ stamp: PassportStamp) -> some View {
        let continent = Continent(rawValue: stamp.id)
        let title: String = continent?.title ?? stamp.id
        let visited = stamp.collected > 0
        let symbol = stamp.isComplete ? "checkmark.seal.fill" : stampSymbol(for: continent)
        let ink: Color = stamp.isComplete ? Color.plum : (visited ? Color.terracotta : Color.ink.opacity(0.35))
        let fill: Color = stamp.isComplete ? Color.sunrise : (visited ? Color.sunrise.opacity(0.2) : Color.clear)
        let dash: [CGFloat] = stamp.isComplete ? [] : [6, 4]
        let tilt = visited ? Double(Flavor.stableIndex(stamp.id, count: 13) - 6) : 0
        return VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 28))
                .foregroundStyle(ink)
                .frame(width: 68, height: 68)
                .background(fill, in: Circle())
                .overlay {
                    Circle().strokeBorder(ink, style: StrokeStyle(lineWidth: 2, dash: dash))
                }
                .rotationEffect(.degrees(tilt))
            Text(title)
                .font(.cozy(13, relativeTo: .footnote).weight(.bold))
                .multilineTextAlignment(.center)
            Text(verbatim: "\(stamp.collected)/\(stamp.total)")
                .font(.cozy(12, relativeTo: .caption))
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("collect.book.progress", title, stamp.collected, stamp.total))
    }

    private func stampSymbol(for continent: Continent?) -> String {
        guard let continent else { return "globe" }
        switch continent {
        case .africa, .europe: return "globe.europe.africa.fill"
        case .asia, .oceania: return "globe.asia.australia.fill"
        case .northAmerica, .southAmerica: return "globe.americas.fill"
        case .ocean: return "water.waves"
        case .dreamland: return "moon.stars.fill"
        }
    }

    private func countryStamp(_ stamp: PassportStamp) -> some View {
        let name = countryName(stamp.id)
        let dash: [CGFloat] = stamp.isComplete ? [] : [6, 4]
        return VStack(spacing: 2) {
            Text(name)
                .font(.cozy(13, relativeTo: .footnote).weight(.bold))
                .multilineTextAlignment(.center)
            Text(verbatim: "\(stamp.collected)/\(stamp.total)")
                .font(.cozy(12, relativeTo: .caption))
        }
        .padding(8)
        .frame(maxWidth: .infinity, minHeight: 56)
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.terracotta, style: StrokeStyle(lineWidth: 2, dash: dash))
        }
        .rotationEffect(.degrees(Double(Flavor.stableIndex(stamp.id, count: 7) - 3)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("collect.book.progress", name, stamp.collected, stamp.total))
    }

    // MARK: - Habitats

    private var habitats: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: tileWidth), spacing: 12, alignment: .top)],
                  spacing: 12) {
            ForEach(SoundCategory.allCases) { category in
                habitatSection(category)
            }
        }
    }

    @ViewBuilder
    private func habitatSection(_ category: SoundCategory) -> some View {
        let items = library.sounds(in: category)
        if !items.isEmpty {
            Section {
                if expanded.contains(category) {
                    ForEach(items) { item in
                        tile(for: item)
                            .riseOnScroll()
                    }
                }
            } header: {
                habitatHeader(category, items: items)
            }
        }
    }

    private func habitatHeader(_ category: SoundCategory, items: [SoundItem]) -> some View {
        let progress = game.book.progress(in: items)
        let isOpen = expanded.contains(category)
        return Button {
            withAnimation(reduceMotion ? nil : .move) {
                expanded.formSymmetricDifference([category])
            }
        } label: {
            HStack(spacing: 10) {
                ProgressRing(value: Double(progress.collected) / Double(items.count),
                             color: category.colors[0], lineWidth: 5)
                    .frame(width: 36, height: 36)
                Text(category.habitat)
                    .font(.display(22, relativeTo: .title2))
                    .multilineTextAlignment(.leading)
                Spacer()
                Text(verbatim: "\(progress.collected)/\(progress.total)")
                    .font(.cozy(15, relativeTo: .subheadline))
                Image(systemName: "chevron.down")
                    .rotationEffect(.degrees(isOpen ? 180 : 0))
                    .font(.cozy(15, relativeTo: .subheadline).weight(.bold))
            }
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.game)
        .accessibilityLabel(L("collect.book.progress", category.habitat, progress.collected, progress.total))
        .accessibilityValue(isOpen ? L("collect.book.expanded") : L("collect.book.collapsed"))
        .accessibilityAddTraits(.isHeader)
    }

    private func tile(for item: SoundItem) -> some View {
        let level = game.book.level(for: item.id)
        let isMet = level != .unmet
        let isLocked = !purchases.entitlements.isUnlocked(item)
        let name: String = isMet ? library.name(item) : L("collect.mystery")
        let border: Color = isMet ? item.category.foreground : Color.ink.opacity(0.25)
        let dash: [CGFloat] = isMet ? [] : [6, 5]
        return Button {
            open(item)
        } label: {
            VStack(spacing: 6) {
                thumbnail(item, isMet: isMet)
                    .overlay(alignment: .bottomTrailing) {
                        if isLocked { LockedBadge() }
                    }
                Text(name)
                    .font(.cozy(13, relativeTo: .footnote).weight(.bold))
                    .multilineTextAlignment(.center)
                Text(level.title)
                    .font(.cozy(11, relativeTo: .caption2))
                    .multilineTextAlignment(.center)
            }
            .padding(10)
            .frame(maxWidth: .infinity, minHeight: 130)
            .foregroundStyle(Color.ink)
            .environment(\.colorScheme, .light)
            .background(isMet ? Color.paper : Color.foggy,
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(border, style: StrokeStyle(lineWidth: 2, dash: dash))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.game)
        .accessibilityLabel(L("collect.book.tile", name, level.title))
        .accessibilityValue(isLocked ? L("collect.locked") : "")
        .accessibilityHint(isLocked ? L("collect.book.unlockHint") : L("collect.book.openHint"))
    }

    private func thumbnail(_ item: SoundItem, isMet: Bool) -> some View {
        let tilt = isMet ? Double(Flavor.stableIndex(item.id, count: 17) - 8) : 0
        return Color.clear
            .frame(width: 64, height: 64)
            .overlay {
                CritterPhoto(item: item, revealed: isMet)
            }
            .clipShape(Circle())
            .allowsHitTesting(false)
            .rotationEffect(.degrees(tilt))
    }

    /// Unlocked critters open their card; locked ones explain how to unlock them.
    private func open(_ item: SoundItem) {
        if purchases.entitlements.isUnlocked(item) {
            game.isCardSheetOpen = true
            selected = item
        } else {
            lockedSelection = item
        }
    }
}

/// The card in a sheet. The card itself stops its sound when the sheet closes.
private struct BookCardSheet: View {
    let item: SoundItem
    let close: () -> Void

    @EnvironmentObject private var game: GameStore

    var body: some View {
        NavigationStack {
            CritterCardScreen(item: item)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(L("collect.done")) { close() }
                    }
                }
        }
        // Swiping the sheet away mid-celebration would make the root view celebrate again.
        .interactiveDismissDisabled(game.newlyCollected != nil)
        .accessibilityHidden(game.newlyCollected != nil)
        // A sheet covers the root view, so the celebration has to appear here too.
        .overlay {
            if let found = game.newlyCollected {
                CelebrationView(item: found) { game.newlyCollected = nil }
            }
        }
        .gameScreen()
    }
}
