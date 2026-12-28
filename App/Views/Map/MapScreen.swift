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
    /// The country shown in the middle of the strip below the globe.
    @State private var focus: String?
    /// The region picked inside that country.
    @State private var area: Region?
    @AppStorage("wildear.crt") private var crt = true
    @Environment(\.layoutDirection) private var direction
    @State private var sheet: MapSheet?
    @State private var isVisible = false
    @State private var placedCamera = false

    var body: some View {
        NavigationStack {
            mapView
                .background(Color.plum.ignoresSafeArea())
                .overlay {
                    if !globe.isDrawn { GlobeSkeleton().transition(.opacity) }
                }
                .animation(.easeOut(duration: 0.4), value: globe.isDrawn)
                .overlay(alignment: .bottom) { controls }
                // The globe's readout and scale sit top left in every language, so the buttons stay right.
                .overlay(alignment: direction == .rightToLeft ? .topLeading : .topTrailing) {
                    VStack(spacing: 8) {
                        zoomButtons
                        roundButton(crt ? "tv.fill" : "tv", label: L("map.crt")) { crt.toggle() }
                            .accessibilityAddTraits(crt ? .isSelected : [])
                    }
                        .padding(12)
                        .foregroundStyle(Color.ink)
                }
                .navigationTitle(L("map.title"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { toolbarContent }
                // The globe is dark; keep the bars readable over it.
                .toolbarBackground(Color.nightTop, for: .navigationBar)
                .toolbarBackground(.visible, for: .navigationBar)
        }
        .onAppear { appear() }
        .onDisappear {
            isVisible = false
            refresh()
        }
        .onChange(of: state) { _, _ in refresh() }
        .onChange(of: focus) { _, code in
            if let code { turn(to: code) }
        }
        .onChange(of: game.exploration.homeCountry) { _, code in
            if let code { show(code) }
        }
        .sheet(item: $sheet, onDismiss: sheetClosed) { shown in
            sheetContent(shown)
        }
    }

    private var mapView: some View {
        GlobeView(controller: globe, countries: library.map.countries, regions: library.regions)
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
        VStack(spacing: 8) {
            if radio.isOnAir, let item = radio.current { radioBar(item) }
            HStack(spacing: 8) {
                surpriseButton
                if regionsHere.isEmpty { continentChips } else { regionChips }
            }
            .padding(.horizontal, 12)
            countryStrip
        }
        .padding(.bottom, 10)
        .foregroundStyle(Color.ink)
        .animation(reduceMotion ? nil : .move, value: focus)
        .animation(reduceMotion ? nil : .move, value: radio.isOnAir)
    }

    private var tour: [MapCountry] { library.map.tour(of: critterCountries) }

    private var continentChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(Continent.land) { continent in
                    let isHere = focus.flatMap { library.map.country(code: $0)?.continent } == continent
                    Button {
                        if let code = tour.first(where: { $0.continent == continent })?.code { show(code) }
                    } label: {
                        Text(continent.title)
                            .font(.cozy(14, relativeTo: .subheadline).weight(.bold))
                            .foregroundStyle(isHere ? Color.plum : Color.ink)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 44)
                            .gameFace(isHere ? Color.sunrise : Color.paper, in: Capsule())
                    }
                    .buttonStyle(.game)
                    .accessibilityAddTraits(isHere ? .isSelected : [])
                }
            }
        }
    }

    private var regionsHere: [Region] {
        library.regions.filter { $0.country == focus }
    }

    /// Inside a country with regions: a way back out, then each region.
    private var regionChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                Button {
                    focus = nil
                    area = nil
                    globe.fly(lon: 40, lat: 15, span: 90)
                } label: {
                    Image(systemName: "globe")
                        .frame(width: 44, height: 44)
                        .gameFace(Color.paper, in: Circle())
                }
                .buttonStyle(.game)
                .accessibilityLabel(Text(L("map.jump")))

                ForEach(regionsHere) { region in
                    let isHere = area == region
                    Button {
                        if isHere { sheet = .place(.region(region)) } else { visit(region) }
                    } label: {
                        Text(verbatim: region.name)
                            .font(.cozy(14, relativeTo: .subheadline).weight(.bold))
                            .foregroundStyle(isHere ? Color.plum : Color.ink)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 44)
                            .gameFace(isHere ? Color.sunrise : Color.paper, in: Capsule())
                    }
                    .buttonStyle(.game)
                    .accessibilityAddTraits(isHere ? .isSelected : [])
                }
            }
        }
    }

    private func visit(_ region: Region) {
        area = region
        guard region.center.count >= 2 else { return }
        globe.fly(lon: region.center[0], lat: region.center[1], span: max(region.span * 1.3, 9))
    }

    /// Swipe through the lands; the globe turns to whichever card is in front.
    private var countryStrip: some View {
        GeometryReader { strip in
            cards(width: strip.size.width)
        }
        .frame(height: 84)
    }

    private func cards(width: CGFloat) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 10) {
                ForEach(tour) { country in
                    countryCard(country)
                        .id(country.code)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.viewAligned)
        .scrollPosition(id: $focus)
        .contentMargins(.leading, 12, for: .scrollContent)
        // Room after the last card, so that it too can come to the front.
        .contentMargins(.trailing, max(12, width - 222), for: .scrollContent)
    }

    private func countryCard(_ country: MapCountry) -> some View {
        let sounds = library.sounds(inCountry: country.code)
        let progress = game.book.progress(in: sounds)
        let friend = sounds.first { game.book.has($0.id) && $0.photo != nil }
        return Button {
            if focus == country.code { sheet = .place(.country(country.code)) } else { focus = country.code }
        } label: {
            HStack(spacing: 10) {
                AsyncImage(url: friend?.photo?.url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        Image(systemName: "cloud.fog.fill")
                            .font(.system(size: 22))
                            .foregroundStyle(Color.plum.opacity(0.5))
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(Color.sunrise.opacity(0.35))
                            .overlay {
                                if friend?.photo != nil && phase.error == nil { Shimmer() }
                            }
                    }
                }
                .frame(width: 52, height: 52)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(countryName(country.code))
                        .font(.cozy(17, relativeTo: .headline).weight(.bold))
                        .lineLimit(1)
                    CountUp(value: progress.collected) { "\($0) / \(progress.total)" }
                        .font(.cozy(14, relativeTo: .subheadline))
                    ProgressView(value: Double(progress.collected), total: Double(max(progress.total, 1)))
                        .tint(Color.terracotta)
                }
            }
            .padding(10)
            .frame(width: 210, height: 76)
            .paperCard(radius: 18)
            .overlay {
                RoundedRectangle(cornerRadius: 18)
                    .strokeBorder(focus == country.code ? Color.sunrise : .clear, lineWidth: 3)
            }
        }
        .buttonStyle(.game)
    }

    private var surpriseButton: some View {
        Button(action: surprise) {
            Label(L("map.surprise"), systemImage: "sparkles")
                .font(.cozy(16, relativeTo: .headline).weight(.bold))
                .foregroundStyle(Color.plum)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .frame(minHeight: 48)
                .gameFace(in: Capsule())
        }
        .buttonStyle(.game)
        .magnetic()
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
                .contentTransition(.symbolEffect(.replace))
                .font(.system(size: 20, weight: .bold))
                .frame(width: 48, height: 48)
                .gameFace(Color.paper, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.game)
        .accessibilityLabel(Text(label))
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
            let isSinging = radio.isOnAir && radio.current?.country == country.code
            guard isSuggested || isSinging || friend != nil else { continue }
            pins.append(GlobePin(id: country.code, lon: country.center[0], lat: country.center[1],
                                 label: countryName(country.code),
                                 photo: isSuggested ? nil : friend?.photo?.url.absoluteString,
                                 mark: isSuggested ? "!" : (isSinging && friend == nil ? "♪" : nil),
                                 singing: isSinging))
        }
        // The first of two crowded pins wins, so the suggestion goes first.
        pins.sort { $0.mark != nil && $1.mark == nil }
        pins.append(GlobePin(id: "sea", lon: Self.sea.lon, lat: Self.sea.lat, label: L("map.sea.title"), mark: "≈"))
        pins.append(GlobePin(id: "dreamland", lon: Self.dreamland.lon, lat: Self.dreamland.lat,
                             label: dreamlandTitle,
                             mark: Exploration.dreamlandRevealed(book: game.book) ? "✦" : "?"))
        var fog = clarity
        fog["DREAM"] = Exploration.dreamlandRevealed(book: game.book) ? 1 : 0
        return GlobeState(clarity: fog, pins: pins, selected: area == nil ? focus : nil, region: area?.id,
                          crt: crt, paused: !isVisible || sheet != nil, still: reduceMotion)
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
        globe.update(next.paused ? GlobeState(crt: crt, still: reduceMotion) : next)
    }

    // MARK: - Moving around

    /// Brings a country to the front of the strip and the globe.
    private func show(_ code: String) {
        if focus == code { turn(to: code) } else { focus = code }
    }

    private func turn(to code: String) {
        guard let country = library.map.country(code: code), country.center.count >= 2 else { return }
        if code != suggestion { suggestion = nil }
        if area?.country != code { area = nil }
        // The longest outline stands for the mainland.
        let ring = country.rings.max { $0.count < $1.count } ?? []
        let lons = ring.map { $0[0] }, lats = ring.map { $0[1] }
        let span = max((lons.max() ?? 0) - (lons.min() ?? 0), (lats.max() ?? 0) - (lats.min() ?? 0))
        // Countries with regions fill the screen, so that their parts can be told apart.
        let isMapped = library.regions.contains { $0.country == code }
        globe.fly(lon: country.center[0], lat: country.center[1],
                  span: isMapped ? min(max(span * 0.8, 14), 55) : max(span, 8))
    }

    private func jump(to continent: Continent) {
        suggestion = nil
        UISound.travel.play()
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
        case .region(let region):
            show(region.country)
            area = region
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
        suggestion = code
        UISound.travel.play()
        show(code)
        AccessibilityNotification.Announcement(L("map.surprise.found", countryName(code))).post()
    }

    private func tapped(_ tap: GlobeTap) {
        suggestion = nil
        switch tap {
        case .pin("sea"): sheet = .place(.sea)
        case .pin("dreamland"): sheet = .place(.dreamland)
        case .pin(let code): sheet = .place(.country(code))
        case .point(let lon, let lat, let zoom):
            if let region = library.regions.first(where: { $0.contains(lon: lon, lat: lat) }) {
                // The first tap flies in; once close, a tap opens the region's story.
                if focus == region.country && zoom >= 3.4 {
                    area = region
                    sheet = .place(.region(region))
                } else {
                    show(region.country)
                }
            } else if let country = library.map.country(lon: lon, lat: lat) {
                if critterCountries.contains(country.code) { focus = country.code }
                sheet = .place(.country(country.code))
            } else if abs(lon - Self.dreamland.lon) < 14 && abs(lat - Self.dreamland.lat) < 9 {
                sheet = .place(.dreamland)
            }
        }
    }
}
