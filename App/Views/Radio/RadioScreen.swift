import SwiftUI

private struct RadioPaywallRequest: Identifiable {
    let id = UUID()
    let continent: Continent?
}

/// A cozy retro radio: pick a station and a mood, and let the critters keep you company.
struct RadioScreen: View {
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var player: AudioPlayer
    @EnvironmentObject private var radio: RadioController
    @EnvironmentObject private var game: GameStore
    @EnvironmentObject private var purchases: PurchaseStore

    @State private var station: Station = .everywhere
    @State private var mood: RadioMood = .any
    @State private var stations: [Station] = [.everywhere]
    @State private var choosingStation = false
    @State private var paywall: RadioPaywallRequest?
    @State private var cardItem: SoundItem?

    @ScaledMetric(relativeTo: .title) private var playSize: CGFloat = 84

    /// Sound is coming out of the radio right now.
    private var isAudible: Bool { radio.isOnAir && player.isPlaying }

    /// The radio is set to what the dial and mood show.
    private var isTuned: Bool { radio.queue != nil && radio.station == station && radio.mood == mood }

    private var hasEnough: Bool {
        RadioQueue.playable(station, mood: mood, from: library.sounds, entitlements: purchases.entitlements)
            .count >= RadioQueue.minimumTracks
    }

    private var shownItem: SoundItem? {
        isAudible || isTuned ? radio.current : nil
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    radioSet
                    moodPicker
                    if !hasEnough { quietStation }
                    if let item = shownItem {
                        RadioNowPlaying(item: item, stationName: (radio.station ?? station).radioName) {
                            cardItem = item
                        }
                    }
                    if radio.queue != nil {
                        RadioSleepTimer(selected: radio.sleepMinutes) { radio.setSleepTimer($0) }
                    }
                    mixerLink
                }
                .padding()
            }
            .nightSky()
            .navigationTitle(L("radio.title"))
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(item: $cardItem) { CritterCardScreen(item: $0) }
        }
        .onAppear { setUp() }
        .onChange(of: station) { _, _ in retuneIfPlaying() }
        .onChange(of: mood) { _, _ in retuneIfPlaying() }
        .sheet(isPresented: $choosingStation) {
            RadioStationPicker(stations: stations, selected: station) { station = $0 }
        }
        .sheet(item: $paywall) { request in
            PaywallView(continent: request.continent)
        }
        .sensoryFeedback(.selection, trigger: station)
    }

    // MARK: - The set

    private var radioSet: some View {
        VStack(spacing: 16) {
            Button { choosingStation = true } label: {
                RadioDial(name: station.radioName, position: dialPosition, isOnAir: isAudible)
            }
            .buttonStyle(.game)
            .accessibilityLabel(L("radio.dial"))
            .accessibilityValue(station.radioName)
            .accessibilityHint(L("radio.dial.hint"))

            speaker

            controls

            Button { choosingStation = true } label: {
                Label(L("radio.station.choose"), systemImage: "dial.medium.fill")
                    .font(.cozy(16, relativeTo: .headline).weight(.bold))
                    .foregroundStyle(Color(hex: 0xFFF1D8))
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.game)
        }
        .padding(16)
        .background(
            LinearGradient(colors: [Color(hex: 0xB9623C), Color(hex: 0x7C4A32)],
                           startPoint: .top, endPoint: .bottom),
            in: RoundedRectangle(cornerRadius: 32, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .strokeBorder(Color.ink, lineWidth: 3)
                .allowsHitTesting(false)
        }
        .background {
            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .fill(Color.black.opacity(0.35))
                .offset(y: 6)
        }
    }

    private var speaker: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.plum)
            VStack(spacing: 7) {
                ForEach(0..<6, id: \.self) { _ in
                    Capsule()
                        .fill(Color(hex: 0xFFF1D8).opacity(0.18))
                        .frame(height: 3)
                }
            }
            .padding(.horizontal, 20)
            if isAudible {
                WaveView(colors: [.sunrise, .peach, .sky], amplitude: 12)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
        }
        .frame(height: 76)
        .accessibilityHidden(true)
    }

    private var controls: some View {
        HStack(spacing: 24) {
            stepButton("backward.fill", label: L("radio.previous")) { radio.previous() }

            Button { playOrPause() } label: {
                Image(systemName: isAudible ? "pause.fill" : "play.fill")
                    .contentTransition(.symbolEffect(.replace))
                    .font(.system(size: playSize * 0.4, weight: .bold))
                    .frame(width: playSize, height: playSize)
                    .gameFace(in: Circle())
            }
            .buttonStyle(.game)
            .disabled(!isAudible && !isTuned && !hasEnough)
            .opacity(isAudible || isTuned || hasEnough ? 1 : 0.5)
            .soundRipples(radio.isOnAir ? radio.current?.id : nil)
            .magnetic()
            .accessibilityLabel(isAudible ? L("radio.pause") : L("radio.play"))

            stepButton("forward.fill", label: L("radio.next")) { radio.next() }
        }
    }

    private func stepButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        let enabled = isAudible || isTuned
        return Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Color.ink)
                .frame(width: 56, height: 56)
                .background(Color(hex: 0xFFF1D8), in: Circle())
        }
        .buttonStyle(.game)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.4)
        .accessibilityLabel(label)
    }

    private var moodPicker: some View {
        RadioChipRow {
            ForEach(RadioMood.allCases) { choice in
                RadioChip(title: choice.title, isOn: mood == choice) { mood = choice }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(L("radio.mood"))
    }

    // MARK: - Below the set

    private var quietStation: some View {
        let locked = library.sounds.filter {
            station.includes($0) && mood.includes($0) && !purchases.entitlements.isUnlocked($0)
        }
        let open = RadioQueue.playable(station, mood: mood, from: library.sounds,
                                       entitlements: purchases.entitlements)
        let unlockWouldFill = !locked.isEmpty && open.count + locked.count >= RadioQueue.minimumTracks

        return VStack(spacing: 10) {
            PipView(mood: .sleepy, size: 100)
                .accessibilityHidden(true)
            Text(L("radio.few.title"))
                .font(.display(21, relativeTo: .title3))
                .accessibilityAddTraits(.isHeader)
            Text(L("radio.few.body", RadioQueue.minimumTracks))
                .font(.cozy(16))
            if unlockWouldFill {
                HStack(spacing: 8) {
                    LockedBadge()
                    Text(L("radio.few.locked"))
                        .font(.cozy(15, relativeTo: .subheadline))
                }
                Button { offer(for: locked) } label: {
                    Text(L("radio.unlock"))
                        .font(.cozy(17, relativeTo: .headline).weight(.bold))
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .gameFace(in: Capsule())
                }
                .buttonStyle(.game)
            }
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(Color.ink)
        .padding(18)
        .frame(maxWidth: .infinity)
        .paperCard()
    }

    private var mixerLink: some View {
        NavigationLink {
            MixerScreen()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 26))
                    .foregroundStyle(Color.terracotta)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("radio.mix.title"))
                        .font(.display(20, relativeTo: .title3))
                    Text(L("radio.mix.subtitle"))
                        .font(.cozy(14, relativeTo: .footnote))
                }
                .multilineTextAlignment(.leading)
                Spacer()
                Image(systemName: "chevron.forward")
                    .accessibilityHidden(true)
            }
            .foregroundStyle(Color.ink)
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 44)
            .paperCard(radius: 20)
        }
        .buttonStyle(.game)
    }

    // MARK: - Actions

    private var dialPosition: Double {
        guard stations.count > 1, let index = stations.firstIndex(of: station) else { return 0 }
        return Double(index) / Double(stations.count - 1)
    }

    private func setUp() {
        stations = availableStations()
        // Every time: the map may have tuned the radio since this screen was last shown.
        if let onAir = radio.station {
            station = onAir
            mood = radio.mood
        }
    }

    private func availableStations() -> [Station] {
        let dreaming = Exploration.dreamlandRevealed(book: game.book)
        let continents = Continent.allCases.filter { continent in
            (continent != .dreamland || dreaming) && library.sounds.contains { $0.continent == continent }
        }
        let habitats = SoundCategory.allCases.filter { !library.sounds(in: $0).isEmpty }
        var counts: [String: Int] = [:]
        for item in library.sounds {
            if let code = item.country { counts[code, default: 0] += 1 }
        }
        let codes: [String] = counts.filter { $0.value >= RadioQueue.minimumTracks }
            .map { $0.key }
            .sorted { countryName($0).localizedStandardCompare(countryName($1)) == .orderedAscending }

        var result: [Station] = [.everywhere]
        result += continents.map { Station.continent($0) }
        result += habitats.map { Station.habitat($0) }
        result += codes.map { Station.country($0) }
        return result
    }

    private func playOrPause() {
        if isAudible || isTuned {
            radio.togglePause()
        } else {
            tune()
        }
    }

    private func retuneIfPlaying() {
        if isAudible && !isTuned { tune() }
    }

    /// Does nothing when the station is too quiet; the screen already says so.
    private func tune() {
        radio.start(station, mood: mood, sounds: library.sounds, entitlements: purchases.entitlements)
    }

    private func offer(for locked: [SoundItem]) {
        let continents = Set(locked.compactMap { $0.continent })
        var only: Continent?
        if continents.count == 1, let first = continents.first, Continent.land.contains(first) {
            only = first
        }
        paywall = RadioPaywallRequest(continent: only)
    }
}

/// What is on air. A critter you have not met stays a mystery voice until it is collected.
private struct RadioNowPlaying: View {
    let item: SoundItem
    let stationName: String
    let openCard: () -> Void

    @EnvironmentObject private var library: Library
    @EnvironmentObject private var player: AudioPlayer
    @EnvironmentObject private var game: GameStore
    @Environment(\.dynamicTypeSize) private var typeSize

    private var isMet: Bool { game.book.has(item.id) }
    private var name: String { isMet ? library.name(item) : L("radio.mystery") }
    private var failed: Bool { player.failed && player.current?.id == item.id }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L("radio.onAir", stationName))
                .font(.cozy(14, relativeTo: .footnote).weight(.bold))
                .foregroundStyle(Color.terracotta)
            summary
            if !isMet {
                Text(L("radio.collectHint"))
                    .font(.cozy(14, relativeTo: .footnote))
            }
            if failed {
                Text(L("radio.loadFailed"))
                    .font(.cozy(15, relativeTo: .subheadline))
            }
            credits
            Button(action: openCard) {
                Label(L("radio.openCard"), systemImage: "rectangle.portrait.on.rectangle.portrait.fill")
                    .font(.cozy(16, relativeTo: .headline).weight(.bold))
                    .foregroundStyle(Color.terracotta)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.game)
        }
        .foregroundStyle(Color.ink)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .paperCard()
    }

    private var summary: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 14))
        return layout {
            CritterPhoto(item: item, revealed: isMet)
                .frame(width: 100, height: 100)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            VStack(alignment: .leading, spacing: 4) {
                Text(name)
                    .font(.display(22, relativeTo: .title2))
                if let place {
                    Text(L("radio.recordedIn", place))
                        .font(.cozy(15, relativeTo: .subheadline))
                }
                if let time = item.timeOfDay {
                    Text(L("radio.timeOfDay", time.title))
                        .font(.cozy(15, relativeTo: .subheadline))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    private var place: String? {
        if let code = item.country { return countryName(code) }
        return item.continent?.title
    }

    private var credits: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(L("radio.recordingBy", item.author, item.license))
            // The photo is only on screen once the critter is met.
            if isMet, let photo = item.photo {
                Text(L("radio.photoBy", photo.author, photo.license))
            }
        }
        .font(.cozy(12, relativeTo: .caption))
    }
}
