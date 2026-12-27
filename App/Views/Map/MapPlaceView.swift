import SwiftUI

/// The inside of a map sheet: navigation, a close button and the celebration.
struct MapSheetFrame<Content: View>: View {
    @ViewBuilder var content: Content

    @EnvironmentObject private var game: GameStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            content
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(L("map.done")) { dismiss() }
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
        .onAppear { game.isCardSheetOpen = true }
    }
}

/// A country, the open sea or Dreamland: its fog, its radio and who lives there.
struct MapPlaceView: View {
    let place: MapPlace

    @EnvironmentObject private var library: Library
    @EnvironmentObject private var game: GameStore
    @EnvironmentObject private var radio: RadioController
    @EnvironmentObject private var purchases: PurchaseStore
    @State private var paywallItem: SoundItem?
    @State private var noticeKey: String?

    private var isShowingNotice: Binding<Bool> {
        Binding(get: { noticeKey != nil }, set: { shown in
            if !shown { noticeKey = nil }
        })
    }

    private var countryCode: String? {
        if case .country(let code) = place { return code }
        return nil
    }

    private var mapCountry: MapCountry? {
        countryCode.flatMap { library.map.country(code: $0) }
    }

    private var isHidden: Bool {
        place == .dreamland && !Exploration.dreamlandRevealed(book: game.book)
    }

    private var title: String {
        switch place {
        case .country(let code): countryName(code)
        case .region(let region): region.name
        case .sea: L("map.sea.title")
        case .dreamland: isHidden ? L("map.dreamland.mystery") : L("map.dreamland.title")
        }
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                if isHidden {
                    mysteryCard
                } else {
                    openContent
                }
            }
            .padding()
        }
        .nightSky()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .unlockMoment()
        .sheet(item: $paywallItem) { item in
            PaywallView(continent: item.continent)
        }
        .alert(noticeKey.map { L($0) } ?? "", isPresented: isShowingNotice) {
            Button(L("map.ok"), role: .cancel) {}
        }
    }

    @ViewBuilder
    private var openContent: some View {
        let items = place.sounds(in: library)
        header(items)
        if let country = mapCountry { fogCard(country) }
        if case .region(let region) = place {
            historyCard(tagline: region.tagline, history: region.history, wildlife: region.wildlife)
        }
        if let code = countryCode, let story = library.stories[code] {
            historyCard(tagline: story.tagline, history: story.history, wildlife: story.wildlife)
        }
        if items.isEmpty {
            Text(L("map.noCritters"))
                .font(.cozy())
                .multilineTextAlignment(.center)
                .padding()
        } else {
            radioSection(continent: mapCountry?.continent ?? items.first?.continent)
            ForEach(ordered(items)) { item in
                MapCritterRow(item: item) { paywallItem = item }
            }
        }
    }

    /// Locked critters go last.
    private func ordered(_ items: [SoundItem]) -> [SoundItem] {
        let entitlements = purchases.entitlements
        return items.filter { entitlements.isUnlocked($0) } + items.filter { !entitlements.isUnlocked($0) }
    }

    private func header(_ items: [SoundItem]) -> some View {
        let progress = game.book.progress(in: items)
        return VStack(spacing: 6) {
            Text(title)
                .font(.display(28))
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            if let continent = mapCountry?.continent {
                Text(continent.title)
                    .font(.cozy(15, relativeTo: .subheadline))
            }
            if place == .dreamland {
                Text(L("map.dreamland.found"))
                    .font(.cozy(15, relativeTo: .subheadline))
                    .multilineTextAlignment(.center)
            }
            if progress.total > 0 {
                Text(L("map.progress", progress.collected, progress.total))
                    .font(.cozy(15, relativeTo: .subheadline))
                ProgressView(value: Double(progress.collected), total: Double(progress.total))
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(16)
        .paperCard(radius: 20)
    }

    // MARK: - History

    /// Written in English for now, and marked so VoiceOver reads it that way.
    private func historyCard(tagline: String, history: [Region.Moment], wildlife: String) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(verbatim: tagline)
                .font(.display(20, relativeTo: .title3))
            ForEach(history, id: \.self) { moment in
                HStack(alignment: .top, spacing: 12) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.terracotta)
                        .frame(width: 4)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(verbatim: moment.when)
                            .font(.cozy(14, relativeTo: .footnote).weight(.bold))
                            .foregroundStyle(Color.terracotta)
                        Text(verbatim: moment.text)
                            .font(.cozy(16, relativeTo: .body))
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
            }
            Text(verbatim: wildlife)
                .font(.cozy(15, relativeTo: .subheadline))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .paperCard(radius: 20)
        .environment(\.layoutDirection, .leftToRight)
        .environment(\.locale, Locale(identifier: "en"))
    }

    // MARK: - Fog

    private func fogCard(_ country: MapCountry) -> some View {
        let all = game.exploration.clarity(countries: [country], sounds: library.sounds, book: game.book)
        let clear = all[country.code] ?? 0
        let isHome = country.code == game.exploration.homeCountry
        let symbol: String = clear >= 1 ? "sun.max.fill" : (clear >= 0.5 ? "cloud.sun.fill" : "cloud.fog.fill")
        // A country with no voices clears as the rest of its continent is explored.
        let isQuiet = library.sounds(inCountry: country.code).isEmpty
        var key: String = clear >= 0.5 ? "map.fog.thin" : "map.fog.thick"
        if isQuiet { key = "map.fog.quiet" }
        if clear >= 1 { key = isHome ? "map.fog.home" : "map.fog.clear" }
        return VStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 30))
                .foregroundStyle(Color.terracotta)
                .accessibilityHidden(true)
            Text(L(key))
                .font(.cozy())
                .multilineTextAlignment(.center)
            if clear < 1 { lanternControls(country.code) }
        }
        .frame(maxWidth: .infinity)
        .padding(16)
        .paperCard(radius: 20)
        .sensoryFeedback(.success, trigger: game.exploration.isCleared(country.code))
    }

    @ViewBuilder
    private func lanternControls(_ code: String) -> some View {
        let lanterns = game.wallet.lanterns
        Button {
            if game.lightCountry(code) {
                AccessibilityNotification.Announcement(L("map.lit", countryName(code))).post()
            }
        } label: {
            Label(L("map.light"), systemImage: "flame.fill")
                .font(.cozy(16, relativeTo: .headline).weight(.bold))
                .padding(.horizontal, 18)
                .padding(.vertical, 8)
                .frame(minHeight: 48)
                .gameFace(in: Capsule())
        }
        .buttonStyle(.game)
        .disabled(lanterns == 0)
        .opacity(lanterns == 0 ? 0.5 : 1)

        Text(L("map.lanterns", lanterns))
            .font(.cozy(14, relativeTo: .footnote))
        if lanterns == 0 {
            Text(L("map.lanterns.earn", Wallet.crittersPerLantern))
                .font(.cozy(14, relativeTo: .footnote))
                .multilineTextAlignment(.center)
            if let price = purchases.price(ProductID.lanterns) {
                Button {
                    Task { await buyLanterns() }
                } label: {
                    if purchases.pendingID == ProductID.lanterns {
                        SoundBars()
                    } else {
                        Text(L("map.lanterns.buy", ProductID.lanternsPerPurchase, price))
                    }
                }
                .font(.cozy(15, relativeTo: .subheadline).weight(.bold))
                .frame(minHeight: 44)
                .disabled(purchases.isBusy)
            }
        }
    }

    /// The root alert cannot show over a sheet, so a store note appears here instead.
    private func buyLanterns() async {
        await purchases.buy(ProductID.lanterns)
        if let key = purchases.messageKey {
            purchases.messageKey = nil
            noticeKey = key
        }
    }

    // MARK: - Radio

    private func canPlay(_ station: Station) -> Bool {
        RadioQueue.playable(station, mood: .any, from: library.sounds,
                            entitlements: purchases.entitlements).count >= RadioQueue.minimumTracks
    }

    private func startRadio(_ station: Station) {
        radio.start(station, mood: .any, sounds: library.sounds, entitlements: purchases.entitlements)
    }

    @ViewBuilder
    private func radioSection(continent: Continent?) -> some View {
        let local: Station? = countryCode.map { Station.country($0) }
        let wider: Station? = continent.map { Station.continent($0) }
        if radio.isOnAir, let station = radio.station, station == local || station == wider {
            Button { radio.stop() } label: {
                radioLabel(L("map.radio.stop"), symbol: "stop.fill")
            }
            .buttonStyle(.game)
        } else {
            let hasLocal = local.map { canPlay($0) } ?? false
            let hasWider = wider.map { canPlay($0) } ?? false
            if hasLocal, let local {
                Button { startRadio(local) } label: {
                    radioLabel(L("map.radio.here"), symbol: "dot.radiowaves.left.and.right")
                }
                .buttonStyle(.game)
            }
            if hasWider, let wider, let continent {
                Button { startRadio(wider) } label: {
                    radioLabel(countryCode == nil ? L("map.radio.here") : L("map.radio.continent", continent.title),
                               symbol: "globe")
                }
                .buttonStyle(.game)
            }
            if !hasLocal && !hasWider {
                Text(L("map.radio.few"))
                    .font(.cozy(14, relativeTo: .footnote))
                    .multilineTextAlignment(.center)
            }
        }
    }

    private func radioLabel(_ text: String, symbol: String) -> some View {
        Label(text, systemImage: symbol)
            .font(.cozy(16, relativeTo: .headline).weight(.bold))
            .multilineTextAlignment(.center)
            .foregroundStyle(Color.terracotta)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 48)
            .paperCard(radius: 18)
    }

    // MARK: - Dreamland

    private var mysteryCard: some View {
        VStack(spacing: 14) {
            Image(systemName: "cloud.fog.fill")
                .font(.system(size: 64))
                .foregroundStyle(Color(hex: 0x9C88C9))
                .accessibilityHidden(true)
            Text(L("map.dreamland.mystery"))
                .font(.display(24, relativeTo: .title2))
                .accessibilityAddTraits(.isHeader)
            Text(L("map.dreamland.hint", Exploration.crittersToRevealDreamland, game.book.count))
                .font(.cozy())
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(24)
        .paperCard()
    }
}

/// One neighbour in a place's list.
struct MapCritterRow: View {
    let item: SoundItem
    let onLocked: () -> Void

    @EnvironmentObject private var library: Library
    @EnvironmentObject private var game: GameStore
    @EnvironmentObject private var player: AudioPlayer
    @EnvironmentObject private var purchases: PurchaseStore

    private var isMet: Bool { game.book.has(item.id) }
    private var name: String { isMet ? library.name(item) : L("map.mystery") }
    private var isPlaying: Bool { player.current?.id == item.id && player.isPlaying }

    var body: some View {
        HStack(spacing: 12) {
            if purchases.entitlements.isUnlocked(item) {
                NavigationLink {
                    CritterCardScreen(item: item)
                } label: {
                    info
                }
                .buttonStyle(.game)
                .accessibilityHint(Text(L("map.open.hint")))
                playButton
            } else {
                Button(action: onLocked) {
                    HStack(spacing: 12) {
                        info
                        LockedBadge()
                    }
                }
                .buttonStyle(.game)
                .accessibilityHint(Text(L("map.locked.hint")))
            }
        }
        .padding(12)
        .paperCard(radius: 20)
    }

    private var info: some View {
        HStack(spacing: 12) {
            CritterPhoto(item: item, revealed: isMet)
                .frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(name)
                    .font(.display(18, relativeTo: .headline))
                Text(item.category.title)
                    .font(.cozy(13, relativeTo: .footnote))
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minHeight: 56)
        .contentShape(Rectangle())
    }

    private var playButton: some View {
        Button {
            // A failed player can't resume, so start over.
            if player.failed && player.current?.id == item.id { player.play(item) }
            else { player.toggle(item) }
        } label: {
            Image(systemName: isPlaying ? "pause.circle.fill" : "play.circle.fill")
                .font(.system(size: 40))
                .foregroundStyle(Color.paper, item.category.foreground)
                .frame(minWidth: 48, minHeight: 48)
        }
        .buttonStyle(.game)
        .soundRipples(item.id)
        .accessibilityLabel(Text(isPlaying ? L("map.pause", name) : L("map.play", name)))
        .sensoryFeedback(.selection, trigger: isPlaying)
    }
}
