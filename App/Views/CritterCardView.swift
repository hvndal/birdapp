import SwiftUI

extension SoundCategory {
    /// SF Symbol used for silhouettes and stamps.
    var stampSymbol: String {
        switch self {
        case .birds: "bird.fill"
        case .mammals: "pawprint.fill"
        case .animals: "hare.fill"
        case .insects: "ladybug.fill"
        case .arachnids: "ant.fill"
        case .frogs: "lizard.fill"
        case .ocean: "fish.fill"
        case .fantasy: "moon.stars.fill"
        }
    }
}

/// A critter's card as a screen or sheet body: it scrolls, sits on cream, and stops its sound when left.
struct CritterCardScreen: View {
    let item: SoundItem

    @EnvironmentObject private var player: AudioPlayer
    @EnvironmentObject private var radio: RadioController
    /// True when the radio was already playing this critter as the card opened.
    @State private var openedOverRadio = false

    init(item: SoundItem) {
        self.item = item
    }

    var body: some View {
        ScrollView {
            CritterCardView(item: item)
                .padding()
        }
        .background(Color.cream.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            openedOverRadio = radio.isOnAir && radio.current?.id == item.id && player.isPlaying
        }
        .onDisappear {
            // Only our own sound: another screen (or the radio) may own what is playing.
            if !openedOverRadio && player.current?.id == item.id { player.stop() }
        }
    }
}

/// A collectible paper card for one critter. It does not scroll; place it in a ScrollView.
struct CritterCardView: View {
    let item: SoundItem

    @EnvironmentObject private var library: Library
    @EnvironmentObject private var player: AudioPlayer
    @EnvironmentObject private var game: GameStore
    @EnvironmentObject private var purchases: PurchaseStore
    @ScaledMetric(relativeTo: .title) private var playSize: CGFloat = 76
    @State private var showsPaywall = false

    init(item: SoundItem) {
        self.item = item
    }

    private var record: CritterRecord? { game.book.record(for: item.id) }
    private var level: FriendLevel { game.book.level(for: item.id) }
    private var isMet: Bool { level != .unmet }
    private var isLocked: Bool { !purchases.entitlements.isUnlocked(item) }
    private var isCurrent: Bool { player.current?.id == item.id }
    private var isActive: Bool { isCurrent && player.isPlaying }
    private var hasFailed: Bool { isCurrent && player.failed }
    private var name: String { isMet ? library.name(item) : L("collect.mystery") }

    /// The card gains colour as the friendship grows.
    private var richness: Double {
        switch level {
        case .unmet: 0
        case .heard: 0.35
        case .learned: 0.65
        case .friend: 1
        }
    }

    var body: some View {
        VStack(spacing: 14) {
            portrait
            if isMet, let photo = item.photo {
                photoCredit(photo)
            }
            details
            facts
            if isLocked {
                unlockButton
            } else {
                playButton
            }
            hint
            Divider()
            attribution
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(colors: [item.category.colors[0].opacity(0.35 * richness),
                                    item.category.colors[2].opacity(0.15 * richness)],
                           startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
        .paperCard()
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(level == .friend ? Color.sunrise : item.category.colors[1].opacity(richness),
                              lineWidth: level == .friend ? 4 : 2)
                .allowsHitTesting(false)
        }
        .foregroundStyle(Color.ink)
        .sensoryFeedback(.selection, trigger: isActive)
        .sheet(isPresented: $showsPaywall) {
            PaywallView(continent: item.continent)
        }
    }

    private var portrait: some View {
        // The photo sits in an overlay so that filling the frame never widens the card.
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: 220)
            .overlay {
                CritterPhoto(item: item, revealed: isMet)
                    .saturation(isMet ? 0.55 + 0.45 * richness : 1)
            }
            .overlay(alignment: .bottom) {
                if isActive {
                    WaveView(colors: [Color.paper, item.category.colors[0], Color.paper], amplitude: 10)
                        .frame(height: 60)
                }
            }
            .overlay(alignment: .topTrailing) { portraitBadge }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var portraitBadge: some View {
        if isLocked {
            LockedBadge()
                .padding(12)
        } else if level == .friend {
            Image(systemName: "sparkles")
                .font(.system(size: 30))
                .foregroundStyle(Color.sunrise)
                .padding(12)
        }
    }

    /// The photo's licence asks for the author, the licence and links back.
    private func photoCredit(_ photo: Photo) -> some View {
        VStack(spacing: 0) {
            Text(L("collect.photo.by", photo.author, photo.license))
                .font(.cozy(12, relativeTo: .caption))
                .multilineTextAlignment(.center)
            creditLink(L("collect.photo.source"), to: photo.sourceURL, spoken: L("collect.photo.source"))
            if let deed = photo.licenseDeedURL {
                creditLink(L("collect.photo.licenceTerms"), to: deed, spoken: L("collect.photo.licenceTerms"))
            }
        }
    }

    private var details: some View {
        VStack(spacing: 6) {
            Text(name)
                .font(.display(28))
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            if isMet, let scientific = item.scientificName {
                Text(scientific)
                    .font(.cozy(15, relativeTo: .subheadline))
                    .italic()
                    .multilineTextAlignment(.center)
            }
            Text(isMet ? Flavor.mood(for: item) : L("collect.card.waiting", item.category.habitat))
                .font(.cozy(16))
                .multilineTextAlignment(.center)
            Text(level.title)
                .font(.cozy(14, relativeTo: .footnote).weight(.bold))
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .foregroundStyle(isMet ? Color.plum : Color.ink)
                .background(isMet ? Color.sunrise : Color.ink.opacity(0.1), in: Capsule())
                .accessibilityLabel(L("collect.card.level", level.title))
            if let record {
                Text(L("collect.card.metOn", record.metOn.formatted(date: .long, time: .omitted)))
                    .font(.cozy(13, relativeTo: .footnote))
                Text(L("collect.card.listens", record.listens))
                    .font(.cozy(13, relativeTo: .footnote))
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// Country and continent, as far as they are known.
    private var place: String? {
        var parts: [String] = []
        if let code = item.country { parts.append(countryName(code)) }
        if let continent = item.continent { parts.append(continent.title) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private var facts: some View {
        VStack(spacing: 4) {
            if let place {
                Label(place, systemImage: "mappin.and.ellipse")
                    .accessibilityLabel(L("collect.card.where", place))
            }
            if let time = item.timeOfDay {
                Label(time.title, systemImage: symbol(for: time))
                    .accessibilityLabel(L("collect.card.when", time.title))
            }
        }
        .font(.cozy(14, relativeTo: .footnote))
        .multilineTextAlignment(.center)
    }

    private func symbol(for time: TimeOfDay) -> String {
        switch time {
        case .dawn: "sunrise.fill"
        case .day: "sun.max.fill"
        case .night: "moon.stars.fill"
        }
    }

    private var playButton: some View {
        Button {
            // A failed player cannot resume, so start over.
            if hasFailed { player.play(item) } else { player.toggle(item) }
        } label: {
            Image(systemName: isActive ? "pause.fill" : "play.fill")
                .font(.system(size: playSize * 0.4, weight: .bold))
                .foregroundStyle(Color.plum)
                .frame(width: playSize, height: playSize)
                .background(Color.sunrise, in: Circle())
                .shadow(color: .black.opacity(0.15), radius: 6, y: 3)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(playLabel)
        .accessibilityHint(isMet ? "" : L("collect.card.playHint"))
    }

    private var playLabel: String {
        if isActive { return L("collect.card.pause") }
        return isMet ? L("collect.card.play", name) : L("collect.card.playMystery")
    }

    private var unlockButton: some View {
        Button {
            showsPaywall = true
        } label: {
            Label(L("collect.card.unlock"), systemImage: "lock.fill")
                .font(.cozy(18, relativeTo: .headline).weight(.bold))
                .foregroundStyle(Color.plum)
                .padding(.horizontal, 28)
                .padding(.vertical, 12)
                .frame(minHeight: 48)
                .background(Color.sunrise, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private var hint: some View {
        Text(hintText)
            .font(.cozy(14, relativeTo: .footnote))
            .multilineTextAlignment(.center)
    }

    private var hintText: String {
        if isLocked {
            if let continent = item.continent, ProductID.pack(continent) != nil {
                return L("collect.card.hint.lockedPack")
            }
            return L("collect.card.hint.lockedWorld")
        }
        if hasFailed { return L("collect.card.hint.failed") }
        if isMet { return isActive ? L("collect.card.hint.enjoy") : L("collect.card.hint.again") }
        let seconds = Int(CollectRule.longClipSeconds)
        return isActive ? L("collect.card.hint.keepListening", seconds) : L("collect.card.hint.collect", seconds)
    }

    private var attribution: some View {
        VStack(spacing: 4) {
            Text(L("collect.recording.by", item.author, item.license))
                .font(.cozy(12, relativeTo: .caption))
                .multilineTextAlignment(.center)
            // The original title would give a mystery voice away; Credits has it behind a warning.
            if isMet, let title = item.originalTitle {
                Text(L("collect.originalTitle", title))
                    .font(.cozy(12, relativeTo: .caption))
                    .multilineTextAlignment(.center)
            }
            if let licenseURL = item.licenseURL {
                creditLink(L("collect.licenceTerms"), to: licenseURL,
                           spoken: L("collect.licenceTerms.spoken", item.license))
            }
            creditLink(L("collect.source"), to: item.sourceURL, spoken: L("collect.source.recording"))
        }
    }

    private func creditLink(_ title: String, to url: URL, spoken: String) -> some View {
        Link(destination: url) {
            Text(title)
                .font(.cozy(12, relativeTo: .caption).weight(.bold))
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(spoken)
    }
}
