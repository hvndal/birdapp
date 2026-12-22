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

    var body: some View {
        ScrollView {
            CritterCardView(item: item)
                .padding()
        }
        .background(Color.cream.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear {
            // Only our own sound: another screen may already have started something else.
            if player.current?.id == item.id { player.stop() }
        }
    }
}

/// A collectible paper card for one critter. It does not scroll; place it in a ScrollView.
struct CritterCardView: View {
    let item: SoundItem

    @EnvironmentObject private var player: AudioPlayer
    @EnvironmentObject private var soundBook: SoundBookStore
    @ScaledMetric(relativeTo: .title) private var playSize: CGFloat = 76

    private var record: CritterRecord? { soundBook.book.record(for: item.id) }
    private var level: FriendLevel { soundBook.book.level(for: item.id) }
    private var isMet: Bool { level != .unmet }
    private var isCurrent: Bool { player.current?.id == item.id }
    private var isActive: Bool { isCurrent && player.isPlaying }
    private var hasFailed: Bool { isCurrent && player.failed }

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
            details
            playButton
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
    }

    private var portrait: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(LinearGradient(colors: isMet ? item.category.colors
                                        : [Color.ink.opacity(0.06), Color.ink.opacity(0.12)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .saturation(isMet ? 0.55 + 0.45 * richness : 1)
            if isActive {
                WaveView(colors: [Color.paper, item.category.colors[0], Color.paper], amplitude: 10)
                    .frame(height: 60)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            Image(systemName: item.category.stampSymbol)
                .font(.system(size: 72))
                .foregroundStyle(isMet ? Color.white : Color.ink.opacity(0.28))
                .blur(radius: isMet ? 0 : 2.5)
            if level == .friend {
                Image(systemName: "sparkles")
                    .font(.system(size: 30))
                    .foregroundStyle(Color.sunrise)
                    .padding(12)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            }
        }
        .frame(height: 160)
        .accessibilityHidden(true)
    }

    private var details: some View {
        VStack(spacing: 6) {
            Text(isMet ? item.name : "A mystery voice")
                .font(.display(28))
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            if isMet, let scientific = item.scientificName {
                Text(scientific)
                    .font(.cozy(15, relativeTo: .subheadline))
                    .italic()
                    .multilineTextAlignment(.center)
            }
            Text(isMet ? Flavor.mood(for: item) : "Someone in the \(item.category.habitat) is waiting to meet you.")
                .font(.cozy(16))
                .multilineTextAlignment(.center)
            Text(level.title)
                .font(.cozy(14, relativeTo: .footnote).weight(.bold))
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .foregroundStyle(isMet ? Color.plum : Color.ink)
                .background(isMet ? Color.sunrise : Color.ink.opacity(0.1), in: Capsule())
                .accessibilityLabel("Friendship level: \(level.title)")
            if let record {
                Text("Met on \(record.metOn.formatted(date: .long, time: .omitted))")
                    .font(.cozy(13, relativeTo: .footnote))
                Text(record.listens == 1 ? "1 listen" : "\(record.listens) listens")
                    .font(.cozy(13, relativeTo: .footnote))
            }
        }
        .accessibilityElement(children: .combine)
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
        .accessibilityLabel(isActive ? "Pause" : "Play \(isMet ? item.name : "the mystery voice")")
        .accessibilityHint(isMet ? "" : "Listen to the end to collect")
    }

    private var hint: some View {
        Text(hintText)
            .font(.cozy(14, relativeTo: .footnote))
            .multilineTextAlignment(.center)
    }

    private var hintText: String {
        if hasFailed { return "That sound would not load. Check your connection and tap play to try again." }
        if isMet { return isActive ? "Enjoy the company." : "Tap to listen again." }
        return isActive
            ? "Stay a while. Listen to the very end to collect this one."
            : "Listen to the very end to add this voice to your Sound Book."
    }

    private var attribution: some View {
        VStack(spacing: 4) {
            Text("Recording by \(item.author) · \(item.license)")
                .font(.cozy(12, relativeTo: .caption))
                .multilineTextAlignment(.center)
            // The original title would give a mystery voice away; Credits always lists it.
            if isMet, let title = item.originalTitle {
                Text("Original title: \(title)")
                    .font(.cozy(12, relativeTo: .caption))
                    .multilineTextAlignment(.center)
            }
            if let licenseURL = item.licenseURL {
                Link("Licence terms", destination: licenseURL)
                    .font(.cozy(12, relativeTo: .caption).weight(.bold))
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityLabel("Terms of the \(item.license) licence")
            }
            Link("Source", destination: item.sourceURL)
                .font(.cozy(12, relativeTo: .caption).weight(.bold))
                .frame(minWidth: 44, minHeight: 44)
                .accessibilityLabel("Source of this recording")
        }
    }
}
