import SwiftUI

/// The map itself: sea and land, then drifting fog, then critters.
/// Animatable so that flying somewhere and lifting fog are smooth.
struct MapLayers: View, Animatable {
    var camera: MapCamera
    /// Runs from `liftStep - 1` to `liftStep` while fog lifts.
    var lift: Double
    let liftStep: Double
    let geometry: MapGeometry
    let scene: MapSceneData
    let highlight: String?
    /// False while the map is hidden, so the clouds stop drifting.
    let drifting: Bool

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var animatableData: AnimatablePair<AnimatablePair<Double, Double>, AnimatablePair<Double, Double>> {
        get {
            AnimatablePair(AnimatablePair(camera.x, camera.y), AnimatablePair(log(camera.zoom), lift))
        }
        set {
            camera.x = newValue.first.first
            camera.y = newValue.first.second
            camera.zoom = exp(newValue.second.first)
            lift = newValue.second.second
        }
    }

    var body: some View {
        let progress = min(max(lift - (liftStep - 1), 0), 1)
        ZStack {
            landLayer(progress: progress)
            fogLayer
            topLayer(progress: progress)
        }
    }

    private func landLayer(progress: Double) -> some View {
        let view = self.camera
        let data = self.scene
        let shapes = self.geometry
        let marked = self.highlight
        let dark = colorScheme == .dark
        return Canvas { context, size in
            let painter = MapPainter(camera: view, size: size, dark: dark)
            painter.drawLand(context, geometry: shapes, scene: data, progress: progress, highlight: marked)
        }
    }

    private var fogLayer: some View {
        let view = self.camera
        let data = self.scene
        let dark = colorScheme == .dark
        let still = reduceMotion
        return TimelineView(.animation(minimumInterval: 1.0 / 12.0, paused: still || !drifting)) { timeline in
            let time: Double = still ? 0 : timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                let painter = MapPainter(camera: view, size: size, dark: dark)
                painter.drawFog(context, scene: data, time: time)
            }
        }
    }

    private func topLayer(progress: Double) -> some View {
        let view = self.camera
        let data = self.scene
        let dark = colorScheme == .dark
        let still = reduceMotion
        return Canvas { context, size in
            let painter = MapPainter(camera: view, size: size, dark: dark)
            painter.drawCritters(context, scene: data)
            if !still && progress < 1 {
                painter.drawLifting(context, scene: data, progress: progress)
            }
        }
    }
}

/// Drawing for one frame: a camera, a canvas size and light or dark colours.
struct MapPainter {
    let size: CGSize
    let dark: Bool
    let scale: CGFloat
    let transform: CGAffineTransform
    /// The part of the map on screen, in map coordinates.
    let visible: CGRect

    init(camera: MapCamera, size: CGSize, dark: Bool) {
        self.size = size
        self.dark = dark
        let s = CGFloat(camera.scale(width: Double(size.width), height: Double(size.height)))
        scale = max(s, 0.001)
        let tx = size.width / 2 - CGFloat(camera.x) * scale
        let ty = size.height / 2 - CGFloat(camera.y) * scale
        transform = CGAffineTransform(a: scale, b: 0, c: 0, d: scale, tx: tx, ty: ty)
        visible = CGRect(x: -tx / scale, y: -ty / scale, width: size.width / scale, height: size.height / scale)
    }

    func screen(_ point: CGPoint) -> CGPoint { point.applying(transform) }

    // MARK: - Colours

    private func pick(_ light: UInt32, _ night: UInt32) -> Color { Color(hex: dark ? night : light) }

    static func seaColor(dark: Bool) -> Color { Color(hex: dark ? 0x1C2842 : 0xB4DEE5) }

    private func tint(_ continent: Continent) -> Color {
        switch continent {
        case .africa: pick(0xF4C56A, 0xA9813A)
        case .asia: pick(0xF29E7C, 0xAA604C)
        case .europe: pick(0x9CCB86, 0x55864F)
        case .northAmerica: pick(0xF7B267, 0xA96F38)
        case .oceania: pick(0xD3A5DA, 0x856291)
        case .southAmerica: pick(0x72C5A2, 0x397E66)
        case .ocean: pick(0x7EC8E3, 0x3F6F8A)
        case .dreamland: pick(0xC9A6E8, 0x7A5BB0)
        }
    }

    // MARK: - Sea and land

    func drawLand(_ context: GraphicsContext, geometry: MapGeometry, scene: MapSceneData,
                  progress: Double, highlight: String?) {
        let whole = Path(CGRect(origin: .zero, size: size))
        let water = Gradient(colors: [MapPainter.seaColor(dark: dark), pick(0x9CCEDC, 0x141D33)])
        context.fill(whole, with: .linearGradient(water, startPoint: .zero,
                                                  endPoint: CGPoint(x: 0, y: size.height)))
        drawWaves(context)

        var land = context
        land.concatenate(transform)
        let margin = 12 / scale
        let area = visible.insetBy(dx: -margin, dy: -margin)
        let shown = geometry.shapes.filter { $0.bounds.intersects(area) }

        let shallow = pick(0xE4F5F2, 0x2E456B)
        for shape in shown {
            land.stroke(shape.path, with: .color(shallow), lineWidth: 9 / scale)
        }

        let parchment = pick(0xE9DFCC, 0x494161)
        let border = pick(0x8A6F55, 0x17111F).opacity(0.6)
        for shape in shown {
            land.fill(shape.path, with: .color(parchment))
            let clear = clarity(of: shape.code, scene: scene, progress: progress)
            if clear > 0 {
                land.fill(shape.path, with: .color(tint(shape.continent).opacity(max(clear, 0.15))))
            }
            land.stroke(shape.path, with: .color(border), lineWidth: 1 / scale)
        }

        if let highlight, let shape = geometry.byCode[highlight] {
            land.stroke(shape.path, with: .color(pick(0xA8461F, 0xFFD58A)), lineWidth: 3.5 / scale)
        }
        drawNames(context, shapes: shown, scene: scene)
    }

    private func clarity(of code: String, scene: MapSceneData, progress: Double) -> Double {
        let now = scene.clarity[code] ?? 0
        let before = scene.previous[code] ?? now
        return before + (now - before) * progress
    }

    /// A tile size in degrees that stays close to `points` on screen at any zoom.
    private func tile(_ points: CGFloat) -> CGFloat {
        CGFloat(pow(2, (log2(Double(points / scale))).rounded()))
    }

    private func drawWaves(_ context: GraphicsContext) {
        let step = tile(90)
        let firstColumn = Int((visible.minX / step).rounded(.down)) - 1
        let lastColumn = Int((visible.maxX / step).rounded(.up))
        let firstRow = Int((visible.minY / step).rounded(.down))
        let lastRow = Int((visible.maxY / step).rounded(.up))
        guard firstColumn <= lastColumn, firstRow <= lastRow else { return }
        var waves = Path()
        for row in firstRow...lastRow {
            let shift: CGFloat = row % 2 == 0 ? 0 : 0.5
            for column in firstColumn...lastColumn {
                let p = screen(CGPoint(x: (CGFloat(column) + shift) * step, y: CGFloat(row) * step))
                waves.move(to: CGPoint(x: p.x - 8, y: p.y))
                waves.addQuadCurve(to: CGPoint(x: p.x, y: p.y), control: CGPoint(x: p.x - 4, y: p.y - 4))
                waves.addQuadCurve(to: CGPoint(x: p.x + 8, y: p.y), control: CGPoint(x: p.x + 4, y: p.y + 4))
            }
        }
        context.stroke(waves, with: .color(pick(0xFFFFFF, 0x6A88B0).opacity(0.55)),
                       style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
    }

    private func drawNames(_ context: GraphicsContext, shapes: [MapShape], scene: MapSceneData) {
        guard scale >= 9 else { return }
        var count = 0
        for shape in shapes {
            guard count < 20 else { break }
            guard (scene.clarity[shape.code] ?? 0) >= 0.5, shape.largest.width * scale > 80,
                  visible.contains(shape.center) else { continue }
            let label = Text(countryName(shape.code))
                .font(.cozy(12, relativeTo: .caption))
                .foregroundStyle(pick(0x3A2E2A, 0xFFF1DC))
            context.draw(label, at: screen(shape.center))
            count += 1
        }
    }

    // MARK: - Fog

    func drawFog(_ context: GraphicsContext, scene: MapSceneData, time: Double) {
        drawClouds(context, over: scene.thickFog, strength: 0.9, time: time)
        drawClouds(context, over: scene.thinFog, strength: 0.4, time: time)
        if !scene.dreamlandRevealed { drawMysteryCloud(context, time: time) }
    }

    private func noise(_ i: Int, _ j: Int, _ salt: Int) -> Double {
        let value = sin(Double(i * 127 + j * 311 + salt * 74)) * 43758.5453
        return value - value.rounded(.down)
    }

    private func drawClouds(_ context: GraphicsContext, over fog: Path, strength: Double, time: Double) {
        guard !fog.isEmpty else { return }
        let area = visible.intersection(fog.boundingRect)
        guard !area.isNull, !area.isEmpty else { return }
        var layer = context
        layer.concatenate(transform)
        layer.clip(to: fog)

        let cell = tile(70)
        let color = pick(0xFFFBF3, 0x8F86AE)
        let puff = Gradient(colors: [color.opacity(strength), color.opacity(0)])
        let firstColumn = Int((area.minX / cell).rounded(.down)) - 1
        let lastColumn = Int((area.maxX / cell).rounded(.up))
        let firstRow = Int((area.minY / cell).rounded(.down)) - 1
        let lastRow = Int((area.maxY / cell).rounded(.up))
        for i in firstColumn...lastColumn {
            for j in firstRow...lastRow {
                let a = noise(i, j, 1), b = noise(i, j, 2), c = noise(i, j, 3)
                let sway = CGFloat(sin(time * 0.22 + c * 6.28)) * cell * 0.45
                let bob = CGFloat(cos(time * 0.17 + a * 6.28)) * cell * 0.12
                let center = CGPoint(x: (CGFloat(i) + CGFloat(a)) * cell + sway,
                                     y: (CGFloat(j) + CGFloat(b)) * cell + bob)
                let radius = cell * (0.55 + 0.4 * CGFloat(c))
                let rect = CGRect(x: center.x - radius, y: center.y - radius,
                                  width: radius * 2, height: radius * 2)
                layer.fill(Path(ellipseIn: rect),
                           with: .radialGradient(puff, center: center, startRadius: 0, endRadius: radius))
            }
        }
    }

    /// Screen radius of Dreamland (or the cloud hiding it), also used for taps.
    var dreamlandScreenRadius: CGFloat { max(MapSceneData.dreamlandRadius * scale, 30) }

    private func circle(_ center: CGPoint, _ radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius,
                               width: radius * 2, height: radius * 2))
    }

    private func drawMysteryCloud(_ context: GraphicsContext, time: Double) {
        let r = dreamlandScreenRadius
        var center = screen(MapSceneData.dreamlandCenter)
        guard CGRect(origin: .zero, size: size).insetBy(dx: -r * 2, dy: -r * 2).contains(center) else { return }
        center.y += CGFloat(sin(time * 0.5)) * 3

        // x, y and radius of each puff, as fractions of r.
        let puffs: [[CGFloat]] = [[-0.65, 0.12, 0.52], [-0.15, -0.25, 0.68], [0.45, -0.08, 0.58],
                                  [0.72, 0.25, 0.4], [0.05, 0.22, 0.66]]
        var cloud = Path()
        for puff in puffs {
            cloud.addPath(circle(CGPoint(x: center.x + puff[0] * r, y: center.y + puff[1] * r), puff[2] * r))
        }
        context.fill(cloud, with: .color(pick(0xE7DCF2, 0x6E5A9E)))
        let mark = Text(verbatim: "?")
            .font(.display(26, relativeTo: .title2))
            .foregroundStyle(pick(0x3B2F5C, 0xFFF1DC))
        context.draw(mark, at: center)
    }

    // MARK: - Critters and Dreamland

    /// Dots on screen, no two closer than `spacing`, no more than `cap`.
    func spread(_ dots: [MapCritterDot], spacing: CGFloat, cap: Int) -> [(dot: MapCritterDot, at: CGPoint)] {
        var taken = Set<Int>()
        var result: [(dot: MapCritterDot, at: CGPoint)] = []
        let frame = CGRect(origin: .zero, size: size)
        for dot in dots {
            if result.count >= cap { break }
            let p = screen(dot.point)
            guard frame.contains(p) else { continue }
            let key = Int(p.x / spacing) * 10_000 + Int(p.y / spacing)
            guard taken.insert(key).inserted else { continue }
            result.append((dot: dot, at: p))
        }
        return result
    }

    /// The sea dots as drawn, so taps match what is on screen.
    func seaDots(_ scene: MapSceneData) -> [(dot: MapCritterDot, at: CGPoint)] {
        spread(scene.seaDots, spacing: 30, cap: 40)
    }

    func drawCritters(_ context: GraphicsContext, scene: MapSceneData) {
        if scale >= 6 {
            for entry in spread(scene.landDots, spacing: 24, cap: 60) {
                draw(entry.dot, at: entry.at, radius: 10, in: context)
            }
        }
        for entry in seaDots(scene) {
            let p = entry.at
            var ripple = Path()
            ripple.addEllipse(in: CGRect(x: p.x - 17, y: p.y + 5, width: 34, height: 11))
            context.stroke(ripple, with: .color(pick(0xFFFFFF, 0x6A88B0).opacity(0.8)), lineWidth: 1.5)
            draw(entry.dot, at: p, radius: 11, in: context)
        }
        guard scene.dreamlandRevealed else { return }
        drawDreamland(context)
        if scale >= 8 {
            for entry in spread(scene.dreamDots, spacing: 22, cap: 20) {
                draw(entry.dot, at: entry.at, radius: 9, in: context)
            }
        }
    }

    private func symbol(_ name: String, color: Color, at point: CGPoint, side: CGFloat,
                        in context: GraphicsContext) {
        var image = context.resolve(Image(systemName: name))
        image.shading = .color(color)
        let natural = image.size
        let factor = side / max(natural.width, natural.height, 1)
        let width = natural.width * factor, height = natural.height * factor
        context.draw(image, in: CGRect(x: point.x - width / 2, y: point.y - height / 2,
                                       width: width, height: height))
    }

    private func draw(_ dot: MapCritterDot, at point: CGPoint, radius: CGFloat, in context: GraphicsContext) {
        let disc = circle(point, radius)
        let fill = dot.met ? dot.item.category.colors[1] : pick(0xFFFDF7, 0x322847)
        let glyph = dot.met ? Color.white : pick(0x3A2E2A, 0xFFF1DC).opacity(0.45)
        context.fill(disc, with: .color(fill))
        context.stroke(disc, with: .color(dot.met ? Color.white : pick(0x8A6F55, 0xB9ACD0)), lineWidth: 1.5)
        symbol(dot.item.category.stampSymbol, color: glyph, at: point, side: radius * 1.25, in: context)
        if dot.locked {
            let corner = CGPoint(x: point.x + radius * 0.8, y: point.y + radius * 0.8)
            context.fill(circle(corner, 6), with: .color(Color.plum))
            symbol("lock.fill", color: .white, at: corner, side: 7, in: context)
        }
    }

    private func blob(_ center: CGPoint, _ radius: CGFloat, wobble: Double) -> Path {
        var points: [CGPoint] = []
        for step in 0..<36 {
            let angle = Double(step) / 36 * 2 * .pi
            let bump = 1 + 0.12 * sin(angle * 3 + wobble) + 0.07 * sin(angle * 5 + wobble * 2)
            let r = radius * CGFloat(bump)
            points.append(CGPoint(x: center.x + CGFloat(cos(angle)) * r,
                                  y: center.y + CGFloat(sin(angle)) * r * 0.78))
        }
        var path = Path()
        path.addLines(points)
        path.closeSubpath()
        return path
    }

    private func drawDreamland(_ context: GraphicsContext) {
        let r = dreamlandScreenRadius
        let c = screen(MapSceneData.dreamlandCenter)
        guard CGRect(origin: .zero, size: size).insetBy(dx: -r * 2, dy: -r * 2).contains(c) else { return }
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: c.x + x * r, y: c.y + y * r) }

        let glow = Gradient(colors: [Color(hex: 0xFF9FB2).opacity(0.55), Color(hex: 0xC77DC9).opacity(0)])
        context.fill(circle(c, r * 1.8), with: .radialGradient(glow, center: c, startRadius: 0, endRadius: r * 1.8))
        context.fill(blob(c, r * 1.05, wobble: 1.3), with: .color(pick(0xF8E3B8, 0xC8AE86)))
        let meadow = Gradient(colors: [Color(hex: 0xCDB0EC), Color(hex: 0x8FD1B8)])
        context.fill(blob(c, r * 0.84, wobble: 2.1),
                     with: .linearGradient(meadow, startPoint: at(0, -0.8), endPoint: at(0, 0.8)))

        // Toadstools.
        let spots: [[CGFloat]] = [[-0.45, -0.05, 0.22], [0.12, 0.2, 0.16], [0.42, -0.12, 0.26]]
        for spot in spots {
            let base = at(spot[0], spot[1])
            let w = spot[2] * r
            let stem = CGRect(x: base.x - w * 0.25, y: base.y - w * 0.7, width: w * 0.5, height: w * 0.9)
            context.fill(Path(roundedRect: stem, cornerRadius: w * 0.2), with: .color(Color(hex: 0xFFF1D8)))
            var cap = Path()
            cap.move(to: CGPoint(x: base.x - w, y: base.y - w * 0.6))
            cap.addQuadCurve(to: CGPoint(x: base.x + w, y: base.y - w * 0.6),
                             control: CGPoint(x: base.x, y: base.y - w * 2.4))
            cap.closeSubpath()
            context.fill(cap, with: .color(Color(hex: 0xFF8A7A)))
            context.fill(circle(CGPoint(x: base.x, y: base.y - w * 1.1), w * 0.14), with: .color(.white))
        }

        symbol("moon.stars.fill", color: Color(hex: 0xFFD58A), at: at(0.05, -0.85), side: r * 0.55, in: context)
        symbol("sparkle", color: .white, at: at(-0.85, -0.55), side: r * 0.28, in: context)
        symbol("sparkle", color: .white, at: at(0.9, 0.35), side: r * 0.22, in: context)

        let label = Text(L("map.dreamland.title"))
            .font(.display(15, relativeTo: .footnote))
            .foregroundStyle(pick(0x3B2F5C, 0xFFF1DC))
        context.draw(label, at: at(0, 1.2))
    }

    // MARK: - Fog lifting

    func drawLifting(_ context: GraphicsContext, scene: MapSceneData, progress: Double) {
        let color = pick(0xFFFBF3, 0xB7AED1)
        let rise = CGFloat(progress)
        var layer = context
        layer.opacity = (1 - progress) * 0.9
        for center in scene.lifted {
            let p = screen(center)
            for puff in -1...1 {
                let x = p.x + CGFloat(puff) * 20 * (1 + rise)
                let y = p.y - 55 * rise - CGFloat(abs(puff)) * 3
                layer.fill(circle(CGPoint(x: x, y: y), 13 + 12 * rise), with: .color(color))
            }
        }
    }
}
