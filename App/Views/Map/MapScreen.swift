import SwiftUI

private enum MapSheet: Identifiable {
    case place(MapPlace)
    case list
    case critter(SoundItem)
    case paywall(SoundItem)

    var id: String {
        switch self {
        case .place(let place): place.id
        case .list: "list"
        case .critter(let item): "critter-" + item.id
        case .paywall(let item): "paywall-" + item.id
        }
    }
}

/// The world, under fog until you have met its voices.
struct MapScreen: View {
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var game: GameStore
    @EnvironmentObject private var player: AudioPlayer
    @EnvironmentObject private var radio: RadioController
    @EnvironmentObject private var purchases: PurchaseStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    @State private var camera = MapCamera(x: MapCamera.mapX(lon: 12), y: MapCamera.mapY(lat: 22), zoom: 1)
    @State private var size: CGSize = .zero
    @State private var geometry = MapGeometry.empty
    @State private var scene = MapSceneData()
    @State private var liftStep: Double = 0
    @State private var highlight: String?
    @State private var suggestion: String?
    @State private var sheet: MapSheet?
    @State private var isVisible = false
    @State private var placedCamera = false

    @GestureState private var isPinching = false
    @State private var dragStart: CGPoint?
    @State private var dragged: CGSize = .zero
    @State private var pinchStart: CGPoint?
    @State private var magnified: CGFloat = 1

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                mapView
                    .onAppear { appear(size: proxy.size) }
                    .onChange(of: proxy.size) { _, newSize in resize(newSize) }
            }
            .background(MapPainter.seaColor(dark: colorScheme == .dark).ignoresSafeArea())
            .overlay(alignment: .bottom) { controls }
            .navigationTitle(L("map.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
        }
        .onDisappear { isVisible = false }
        .onChange(of: game.exploration) { _, _ in progressChanged() }
        .onChange(of: game.book.count) { _, _ in progressChanged() }
        .onChange(of: purchases.entitlements) { _, _ in progressChanged() }
        .onChange(of: game.exploration.homeCountry) { _, code in
            if let code { show(code, outline: false) }
        }
        .sheet(item: $sheet, onDismiss: sheetClosed) { shown in
            sheetContent(shown)
        }
    }

    private var mapView: some View {
        MapLayers(camera: camera, lift: liftStep, liftStep: liftStep, geometry: geometry, scene: scene,
                  highlight: highlight, drifting: isVisible && sheet == nil)
            .contentShape(Rectangle())
            .onTapGesture(coordinateSpace: .local) { location in tapped(location) }
            .gesture(panAndZoom)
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
                    Button(L("map.home")) { show(home, outline: true) }
                }
                ForEach(Continent.land) { continent in
                    Button(continent.title) { jump(to: continent) }
                }
                Button(scene.dreamlandRevealed ? L("map.dreamland.title") : L("map.dreamland.mystery")) {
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
        .disabled(scene.critterCountries.isEmpty)
    }

    private var zoomButtons: some View {
        VStack(spacing: 8) {
            roundButton("plus", label: L("map.zoomIn")) { zoomStep(1.6) }
            roundButton("minus", label: L("map.zoomOut")) { zoomStep(1 / 1.6) }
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
        case .critter(let item):
            MapSheetFrame { CritterCardScreen(item: item) }
        case .paywall(let item):
            PaywallView(continent: item.continent)
        }
    }

    private func sheetClosed() {
        game.isCardSheetOpen = false
        // The radio carries on; a single critter from a sheet does not.
        if !radio.isOnAir { player.stop() }
        refresh(geometry)
    }

    // MARK: - Progress

    private func appear(size newSize: CGSize) {
        size = newSize
        isVisible = true
        let shapes = geometry.shapes.isEmpty ? MapGeometry(map: library.map) : geometry
        geometry = shapes
        if !placedCamera && newSize.width > 0 {
            placedCamera = true
            if let code = game.exploration.homeCountry, let shape = shapes.byCode[code] {
                camera = MapFit.camera(for: shape, size: newSize)
            } else {
                camera = camera.clamped(width: Double(newSize.width), height: Double(newSize.height))
            }
        }
        if sheet == nil { refresh(shapes) }
    }

    private func resize(_ newSize: CGSize) {
        if !placedCamera {
            appear(size: newSize)
            return
        }
        size = newSize
        camera = camera.clamped(width: Double(newSize.width), height: Double(newSize.height))
    }

    private func progressChanged() {
        // Wait until the map can be seen, so the fog lifts in front of the player.
        guard isVisible, sheet == nil else { return }
        refresh(geometry)
    }

    private func refresh(_ shapes: MapGeometry) {
        let clarity = game.exploration.clarity(countries: library.map.countries, sounds: library.sounds,
                                               book: game.book)
        let before = scene.clarity.isEmpty ? clarity : scene.clarity
        let lifting = before != clarity
        scene = MapSceneData.make(sounds: library.sounds, geometry: shapes, clarity: clarity, previous: before,
                                  book: game.book, entitlements: purchases.entitlements)
        if lifting {
            withAnimation(.easeOut(duration: 1.6)) { liftStep += 1 }
        }
    }

    // MARK: - Moving around

    private func fly(to target: MapCamera, duration: Double = 0.9) {
        let goal = target.clamped(width: Double(size.width), height: Double(size.height))
        if reduceMotion {
            camera = goal
        } else {
            withAnimation(.easeInOut(duration: duration)) { camera = goal }
        }
    }

    private func show(_ code: String, outline: Bool) {
        guard let shape = geometry.byCode[code] else { return }
        highlight = outline ? code : nil
        suggestion = nil
        fly(to: MapFit.camera(for: shape, size: size))
    }

    private func jump(to continent: Continent) {
        highlight = nil
        suggestion = nil
        fly(to: MapFit.camera(for: continent, size: size))
    }

    /// Moves the map behind the country list to whatever was opened there.
    private func follow(_ place: MapPlace) {
        switch place {
        case .country(let code): show(code, outline: true)
        case .dreamland: jump(to: .dreamland)
        case .sea: break
        }
    }

    private func surprise() {
        let known = scene.critterCountries.filter { geometry.byCode[$0] != nil }
        var pool = known.filter { (scene.clarity[$0] ?? 0) == 0 }
        if pool.isEmpty { pool = known.filter { (scene.clarity[$0] ?? 0) < 1 } }
        if pool.isEmpty { pool = known }
        if pool.count > 1, let last = suggestion { pool.remove(last) }
        guard let code = pool.randomElement() else { return }
        show(code, outline: true)
        suggestion = code
        AccessibilityNotification.Announcement(L("map.surprise.found", countryName(code))).post()
    }

    private func zoomStep(_ factor: Double) {
        var target = camera
        target.zoom = min(max(camera.zoom * factor, MapCamera.minZoom), MapCamera.maxZoom)
        fly(to: target, duration: 0.3)
    }

    private func pan(dx: CGFloat, dy: CGFloat) {
        let width = Double(size.width), height = Double(size.height)
        guard width > 0, height > 0 else { return }
        let scale = camera.scale(width: width, height: height)
        var next = camera
        next.x -= Double(dx) / scale
        next.y -= Double(dy) / scale
        camera = next.clamped(width: width, height: height)
    }

    /// Zooms so that the spot under `point` stays under it.
    private func zoom(by factor: Double, around point: CGPoint) {
        let width = Double(size.width), height = Double(size.height)
        guard width > 0, height > 0, factor > 0 else { return }
        let offsetX = Double(point.x) - width / 2
        let offsetY = Double(point.y) - height / 2
        let oldScale = camera.scale(width: width, height: height)
        let mapX: Double = camera.x + offsetX / oldScale
        let mapY: Double = camera.y + offsetY / oldScale
        var next = camera
        next.zoom = min(max(camera.zoom * factor, MapCamera.minZoom), MapCamera.maxZoom)
        let newScale = next.scale(width: width, height: height)
        next.x = mapX - offsetX / newScale
        next.y = mapY - offsetY / newScale
        camera = next.clamped(width: width, height: height)
    }

    // MARK: - Gestures

    private var panAndZoom: some Gesture {
        let drag = DragGesture(minimumDistance: 6)
            .onChanged { value in dragChanged(value) }
            .onEnded { _ in dragStart = nil }
        let magnify = MagnifyGesture()
            .updating($isPinching) { _, pinching, _ in pinching = true }
            .onChanged { value in pinchChanged(value) }
            .onEnded { _ in pinchStart = nil }
        return drag.simultaneously(with: magnify)
    }

    private func dragChanged(_ value: DragGesture.Value) {
        if dragStart != value.startLocation {
            dragStart = value.startLocation
            dragged = .zero
        }
        let dx = value.translation.width - dragged.width
        let dy = value.translation.height - dragged.height
        dragged = value.translation
        // Two fingers belong to the pinch.
        guard !isPinching else { return }
        pan(dx: dx, dy: dy)
    }

    private func pinchChanged(_ value: MagnifyGesture.Value) {
        if pinchStart != value.startLocation {
            pinchStart = value.startLocation
            magnified = 1
        }
        let factor = value.magnification / magnified
        magnified = value.magnification
        zoom(by: Double(factor), around: value.startLocation)
    }

    private func tapped(_ location: CGPoint) {
        guard size.width > 0 else { return }
        suggestion = nil
        let painter = MapPainter(camera: camera, size: size, dark: false)

        let island = painter.screen(MapSceneData.dreamlandCenter)
        if MapGeometry.distance(island, location) <= painter.dreamlandScreenRadius + 8 {
            highlight = nil
            sheet = .place(.dreamland)
            return
        }
        if let entry = painter.seaDots(scene).first(where: { MapGeometry.distance($0.at, location) <= 24 }) {
            sheet = entry.dot.locked ? .paywall(entry.dot.item) : .critter(entry.dot.item)
            return
        }
        let code = geometry.code(at: location, painter: painter, preferred: scene.critterCountries)
        highlight = code
        if let code { sheet = .place(.country(code)) }
    }
}
