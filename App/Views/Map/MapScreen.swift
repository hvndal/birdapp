import SwiftUI

private enum MapSheet: Identifiable {
    case place(MapPlace)
    case list

    var id: String {
        switch self {
        case .place(let place): place.id
        case .list: "list"
        }
    }
}

/// The world, under fog until you have met its voices.
struct MapScreen: View {
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var game: GameStore
    @EnvironmentObject private var player: AudioPlayer
    @EnvironmentObject private var radio: RadioController
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Where Dreamland and the open-sea pin sit on the globe.
    private static let dreamland = (lon: -130.0, lat: -40.0)
    private static let sea = (lon: -32.0, lat: 28.0)

    @StateObject private var globe = GlobeController()
    @State private var suggestion: String?
    @State private var sheet: MapSheet?
    @State private var isVisible = false
    @State private var placedCamera = false

    var body: some View {
        NavigationStack {
            mapView
                .background(Color.plum.ignoresSafeArea())
                .overlay(alignment: .bottom) { controls }
                .navigationTitle(L("map.title"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { toolbarContent }
        }
        .onAppear { appear() }
        .onDisappear {
            isVisible = false
            refresh()
        }
        .onChange(of: state) { _, _ in refresh() }
        .onChange(of: game.exploration.homeCountry) { _, code in
            if let code { show(code) }
        }
        .sheet(item: $sheet, onDismiss: sheetClosed) { shown in
            sheetContent(shown)
        }
    }

    private var mapView: some View {
        GlobeView(controller: globe, countries: library.map.countries)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(L("map.a11y.map")))
            .accessibilityHint(Text(L("map.a11y.hint")))
            .accessibilityAction(named: Text(L("map.list"))) { sheet = .list }
    }

    // MARK: - Controls

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Menu {
                if let home = game.exploration.homeCountry {
                    Button(L("map.home")) { show(home) }
                }
                ForEach(Continent.land) { continent in
                    Button(continent.title) { jump(to: continent) }
                }
                Button(dreamlandTitle) {
                    jump(to: .dreamland)
                }
            } label: {
                Label(L("map.jump"), systemImage: "globe.europe.africa.fill")
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button { sheet = .list } label: {
                Label(L("map.list"), systemImage: "list.bullet")
            }
        }
    }

    private var controls: some View {
        VStack(spacing: 10) {
            if let code = suggestion { suggestionBanner(code) }
            if radio.isOnAir, let item = radio.current { radioBar(item) }
            HStack(alignment: .bottom) {
                surpriseButton
                Spacer(minLength: 12)
                zoomButtons
            }
        }
        .padding(12)
        .foregroundStyle(Color.ink)
    }

    private var surpriseButton: some View {
        Button(action: surprise) {
            Label(L("map.surprise"), systemImage: "sparkles")
                .font(.cozy(16, relativeTo: .headline).weight(.bold))
                .foregroundStyle(Color.plum)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .frame(minHeight: 48)
                .background(Color.sunrise, in: Capsule())
                .shadow(color: .black.opacity(0.18), radius: 6, y: 3)
        }
        .buttonStyle(.plain)
        .disabled(critterCountries.isEmpty)
    }

    private var zoomButtons: some View {
        VStack(spacing: 8) {
            roundButton("plus", label: L("map.zoomIn")) { globe.zoom(by: 1.7) }
            roundButton("minus", label: L("map.zoomOut")) { globe.zoom(by: 1 / 1.7) }
        }
    }

    private func roundButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .bold))
                .frame(width: 48, height: 48)
                .background(Color.paper, in: Circle())
                .shadow(color: .black.opacity(0.18), radius: 6, y: 3)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
    }

    private func suggestionBanner(_ code: String) -> some View {
        HStack(spacing: 8) {
            Text(L("map.surprise.found", countryName(code)))
                .font(.cozy(16, relativeTo: .subheadline))
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(L("map.surprise.look")) { sheet = .place(.country(code)) }
                .font(.cozy(16, relativeTo: .subheadline).weight(.bold))
                .frame(minWidth: 44, minHeight: 44)
            Button { suggestion = nil } label: {
                Image(systemName: "xmark")
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(Text(L("map.close")))
        }
        .padding(.leading, 14)
        .padding(.vertical, 4)
        .paperCard(radius: 18)
    }

    private func radioBar(_ item: SoundItem) -> some View {
        let title = game.book.has(item.id) ? library.name(item) : L("map.mystery")
        return HStack(spacing: 8) {
            Image(systemName: "dot.radiowaves.left.and.right")
                .accessibilityHidden(true)
            Text(title)
                .font(.cozy(16, relativeTo: .subheadline))
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button { radio.togglePause() } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(Text(player.isPlaying ? L("map.radio.pause") : L("map.radio.resume")))
            Button { radio.stop() } label: {
                Image(systemName: "stop.fill")
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(Text(L("map.radio.stop")))
        }
        .padding(.leading, 14)
        .padding(.vertical, 4)
        .paperCard(radius: 18)
    }

    // MARK: - Sheets

    @ViewBuilder
    private func sheetContent(_ shown: MapSheet) -> some View {
        switch shown {
        case .place(let place):
            MapSheetFrame { MapPlaceView(place: place) }
                .presentationDetents([.medium, .large])
        case .list:
            MapSheetFrame { MapListView(onOpen: { place in follow(place) }) }
        }
    }

    private func sheetClosed() {
        game.isCardSheetOpen = false
        // The radio carries on; a single critter from a sheet does not.
        if !radio.isOnAir { player.stop() }
        refresh()
    }

    // MARK: - Progress

    private var dreamlandTitle: String {
        Exploration.dreamlandRevealed(book: game.book) ? L("map.dreamland.title") : L("map.dreamland.mystery")
    }

    private var critterCountries: Set<String> {
        Set(library.sounds.compactMap(\.country))
    }

    private var clarity: [String: Double] {
        game.exploration.clarity(countries: library.map.countries, sounds: library.sounds, book: game.book)
    }

    private var state: GlobeState {
        var pins: [GlobePin] = []
        let friends = Dictionary(grouping: library.sounds.filter { $0.country != nil && game.book.has($0.id) },
                                 by: { $0.country! })
        for country in library.map.countries where country.center.count >= 2 {
            let isSuggested = country.code == suggestion
            let friend = friends[country.code]?.first { $0.photo != nil }
            guard isSuggested || friend != nil else { continue }
            pins.append(GlobePin(id: country.code, lon: country.center[0], lat: country.center[1],
                                 label: countryName(country.code),
                                 photo: isSuggested ? nil : friend?.photo?.url.absoluteString,
                                 mark: isSuggested ? "!" : nil))
        }
        // The first of two crowded pins wins, so the suggestion goes first.
        pins.sort { $0.mark != nil && $1.mark == nil }
        pins.append(GlobePin(id: "sea", lon: Self.sea.lon, lat: Self.sea.lat, label: L("map.sea.title"), mark: "≈"))
        pins.append(GlobePin(id: "dreamland", lon: Self.dreamland.lon, lat: Self.dreamland.lat,
                             label: dreamlandTitle,
                             mark: Exploration.dreamlandRevealed(book: game.book) ? "✦" : "?"))
        return GlobeState(clarity: clarity, pins: pins, paused: !isVisible || sheet != nil, still: reduceMotion)
    }

    private func appear() {
        isVisible = true
        globe.onTap = { tapped($0) }
        refresh()
        if !placedCamera, let home = game.exploration.homeCountry {
            placedCamera = true
            show(home)
        }
    }

    /// The globe keeps its old fog while a sheet covers it, so it lifts in front of the player.
    private func refresh() {
        let next = state
        globe.update(next.paused ? GlobeState(still: reduceMotion) : next)
    }

    // MARK: - Moving around

    private func show(_ code: String) {
        guard let country = library.map.country(code: code), country.center.count >= 2 else { return }
        suggestion = nil
        // The longest outline stands for the mainland.
        let ring = country.rings.max { $0.count < $1.count } ?? []
        let lons = ring.map { $0[0] }, lats = ring.map { $0[1] }
        let span = max((lons.max() ?? 0) - (lons.min() ?? 0), (lats.max() ?? 0) - (lats.min() ?? 0))
        globe.fly(lon: country.center[0], lat: country.center[1], span: max(span, 8))
    }

    private func jump(to continent: Continent) {
        suggestion = nil
        if continent == .dreamland {
            globe.fly(lon: Self.dreamland.lon, lat: Self.dreamland.lat, span: 30)
            return
        }
        let preset = MapCamera.preset(continent)
        globe.fly(lon: preset.x - 180, lat: 90 - preset.y, span: continent == .europe ? 35 : 70)
    }

    /// Turns the globe behind the country list to whatever was opened there.
    private func follow(_ place: MapPlace) {
        switch place {
        case .country(let code): show(code)
        case .dreamland: jump(to: .dreamland)
        case .sea: break
        }
    }

    private func surprise() {
        let known = critterCountries.filter { library.map.country(code: $0) != nil }.sorted()
        let fog = clarity
        var pool = known.filter { (fog[$0] ?? 0) == 0 }
        if pool.isEmpty { pool = known.filter { (fog[$0] ?? 0) < 1 } }
        if pool.isEmpty { pool = known }
        if pool.count > 1, let last = suggestion { pool.removeAll { $0 == last } }
        guard let code = pool.randomElement() else { return }
        show(code)
        suggestion = code
        AccessibilityNotification.Announcement(L("map.surprise.found", countryName(code))).post()
    }

    private func tapped(_ tap: GlobeTap) {
        suggestion = nil
        switch tap {
        case .pin("sea"): sheet = .place(.sea)
        case .pin("dreamland"): sheet = .place(.dreamland)
        case .pin(let code): sheet = .place(.country(code))
        case .point(let lon, let lat):
            if let country = library.map.country(lon: lon, lat: lat) {
                sheet = .place(.country(country.code))
            }
        }
    }
}
