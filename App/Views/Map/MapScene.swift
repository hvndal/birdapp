import SwiftUI

/// Somewhere on the map you can open.
enum MapPlace: Hashable, Identifiable {
    case country(String)
    case sea
    case dreamland

    var id: String {
        switch self {
        case .country(let code): "country-" + code
        case .sea: "sea"
        case .dreamland: "dreamland"
        }
    }

    static func isAtSea(_ item: SoundItem) -> Bool {
        item.country == nil && (item.continent == .ocean || item.category == .ocean)
    }

    @MainActor
    func sounds(in library: Library) -> [SoundItem] {
        switch self {
        case .country(let code): library.sounds(inCountry: code)
        case .sea: library.sounds.filter { MapPlace.isAtSea($0) }
        case .dreamland: library.sounds(on: .dreamland)
        }
    }
}

/// One country, ready to draw, in map coordinates (x = lon + 180, y = 90 - lat).
struct MapShape {
    let code: String
    let continent: Continent
    let center: CGPoint
    let bounds: CGRect
    /// The biggest single ring: mainland or main island.
    let largest: CGRect
    let rings: [CGRect]
    let path: Path
}

/// Country paths, built once.
struct MapGeometry {
    /// Biggest first, so small countries are drawn on top of the ones around them.
    let shapes: [MapShape]
    let byCode: [String: MapShape]
    private let smallestFirst: WorldMap

    static let empty = MapGeometry(map: .empty)

    init(map: WorldMap) {
        var built: [MapShape] = []
        for country in map.countries {
            if let shape = MapGeometry.shape(for: country) { built.append(shape) }
        }
        built.sort { MapGeometry.area($0.largest) > MapGeometry.area($1.largest) }
        shapes = built
        byCode = Dictionary(built.map { ($0.code, $0) }, uniquingKeysWith: { first, _ in first })
        let lookup = Dictionary(map.countries.map { ($0.code, $0) }, uniquingKeysWith: { first, _ in first })
        smallestFirst = WorldMap(countries: built.reversed().compactMap { lookup[$0.code] })
    }

    private static func area(_ rect: CGRect) -> CGFloat { rect.width * rect.height }

    private static func point(lon: Double, lat: Double) -> CGPoint {
        CGPoint(x: MapCamera.mapX(lon: lon), y: MapCamera.mapY(lat: lat))
    }

    private static func shape(for country: MapCountry) -> MapShape? {
        var path = Path()
        var rings: [CGRect] = []
        for ring in country.rings {
            let points: [CGPoint] = ring.compactMap { pair in
                pair.count >= 2 ? point(lon: pair[0], lat: pair[1]) : nil
            }
            guard points.count > 2 else { continue }
            var one = Path()
            one.addLines(points)
            one.closeSubpath()
            rings.append(one.boundingRect)
            path.addPath(one)
        }
        guard let largest = rings.max(by: { area($0) < area($1) }) else { return nil }
        let center = country.center.count >= 2
            ? point(lon: country.center[0], lat: country.center[1])
            : CGPoint(x: largest.midX, y: largest.midY)
        return MapShape(code: country.code, continent: country.continent, center: center,
                        bounds: path.boundingRect, largest: largest, rings: rings, path: path)
    }

    /// The country under a tap. Tiny ones are picked by their nearest center.
    func code(at point: CGPoint, painter: MapPainter, preferred: Set<String>) -> String? {
        let mapPoint = point.applying(painter.transform.inverted())
        let inside = smallestFirst.country(lon: Double(mapPoint.x) - 180, lat: 90 - Double(mapPoint.y))?.code
        let scale = painter.scale

        var best: String?
        var bestDistance = CGFloat.greatestFiniteMagnitude
        let reach: CGFloat = inside == nil ? 30 : 14
        for shape in shapes {
            let extent = max(shape.largest.width, shape.largest.height) * scale
            if inside == nil {
                guard extent < 40 else { continue }
            } else {
                // Only a country too small to hit may take a tap from the one around it,
                // and never an invisible speck with nobody living there.
                guard shape.code != inside, extent < 18,
                      extent >= 4 || preferred.contains(shape.code) else { continue }
            }
            let distance = MapGeometry.distance(painter.screen(shape.center), point)
            if distance <= reach && distance < bestDistance {
                best = shape.code
                bestDistance = distance
            }
        }
        if let best { return best }
        if let inside { return inside }

        // At sea, but close to one of a country's islands.
        let slack = 14 / scale
        for shape in shapes {
            guard shape.rings.contains(where: { $0.insetBy(dx: -slack, dy: -slack).contains(mapPoint) })
            else { continue }
            let distance = MapGeometry.distance(painter.screen(shape.center), point)
            if distance < bestDistance {
                best = shape.code
                bestDistance = distance
            }
        }
        return best
    }

    static func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(a.x - b.x, a.y - b.y) }
}

/// A critter shown on the map.
struct MapCritterDot {
    let item: SoundItem
    let point: CGPoint
    let met: Bool
    let locked: Bool
}

/// Everything about the player's progress that the map draws.
struct MapSceneData {
    var clarity: [String: Double] = [:]
    var previous: [String: Double] = [:]
    var thickFog = Path()
    var thinFog = Path()
    /// Centers of countries whose fog has just lifted.
    var lifted: [CGPoint] = []
    var landDots: [MapCritterDot] = []
    var seaDots: [MapCritterDot] = []
    var dreamDots: [MapCritterDot] = []
    var dreamlandRevealed = false
    var critterCountries: Set<String> = []

    static let dreamlandCenter = CGPoint(x: MapCamera.mapX(lon: -130), y: MapCamera.mapY(lat: -40))
    static let dreamlandRadius: CGFloat = 6.5

    /// Open water, for sea critters recorded without a position (lon, lat).
    private static let seaAnchors: [[Double]] = [
        [-40, 30], [-22, -25], [-145, 30], [-118, -10], [160, 35], [75, -28],
        [86, -6], [-36, 48], [165, 14], [-102, -28], [45, -44], [-12, -38], [134, 18], [-138, 46]
    ]

    static func make(sounds: [SoundItem], geometry: MapGeometry, clarity: [String: Double],
                     previous: [String: Double], book: SoundBook, entitlements: Entitlements) -> MapSceneData {
        var scene = MapSceneData()
        scene.clarity = clarity
        scene.previous = previous
        scene.dreamlandRevealed = Exploration.dreamlandRevealed(book: book)

        for shape in geometry.shapes {
            let now = clarity[shape.code] ?? 0
            let before = previous[shape.code] ?? now
            if now < 0.5 { scene.thickFog.addPath(shape.path) }
            else if now < 1 { scene.thinFog.addPath(shape.path) }
            let crossed = (before < 0.5 && now >= 0.5) || (before < 1 && now >= 1)
            if crossed && scene.lifted.count < 12 { scene.lifted.append(shape.center) }
        }

        for item in sounds {
            if let code = item.country { scene.critterCountries.insert(code) }
            let met = book.has(item.id)
            let locked = !entitlements.isUnlocked(item)
            if let code = item.country {
                guard (clarity[code] ?? 0) >= 0.5, let point = position(of: item) else { continue }
                scene.landDots.append(MapCritterDot(item: item, point: point, met: met, locked: locked))
            } else if item.continent == .dreamland {
                guard scene.dreamlandRevealed, let point = position(of: item) else { continue }
                scene.dreamDots.append(MapCritterDot(item: item, point: point, met: met, locked: locked))
            } else if MapPlace.isAtSea(item) {
                let point = position(of: item) ?? seaPosition(of: item)
                scene.seaDots.append(MapCritterDot(item: item, point: point, met: met, locked: locked))
            }
        }
        // Friends first, so they win when dots crowd each other.
        scene.landDots = scene.landDots.filter(\.met) + scene.landDots.filter { !$0.met }
        scene.seaDots = scene.seaDots.filter(\.met) + scene.seaDots.filter { !$0.met }
        return scene
    }

    private static func position(of item: SoundItem) -> CGPoint? {
        guard let lat = item.lat, let lon = item.lon else { return nil }
        return CGPoint(x: MapCamera.mapX(lon: lon), y: MapCamera.mapY(lat: lat))
    }

    private static func seaPosition(of item: SoundItem) -> CGPoint {
        let anchor = seaAnchors[Flavor.stableIndex(item.id, count: seaAnchors.count)]
        let dx = Double(Flavor.stableIndex(item.id + "x", count: 13) - 6)
        let dy = Double(Flavor.stableIndex(item.id + "y", count: 11) - 5)
        return CGPoint(x: MapCamera.mapX(lon: anchor[0] + dx), y: MapCamera.mapY(lat: anchor[1] + dy))
    }
}

/// Cameras that fit a region to whatever shape the screen is.
enum MapFit {
    static func camera(x: Double, y: Double, spanX: Double, spanY: Double, size: CGSize) -> MapCamera {
        let width = Double(size.width), height = Double(size.height)
        guard width > 0, height > 0 else { return MapCamera(x: x, y: y, zoom: 1) }
        let base = MapCamera().scale(width: width, height: height)
        let wanted = min(width / spanX, height / spanY)
        return MapCamera(x: x, y: y, zoom: wanted / base).clamped(width: width, height: height)
    }

    static func camera(for continent: Continent, size: CGSize) -> MapCamera {
        let preset = MapCamera.preset(continent)
        let span: (x: Double, y: Double)
        switch continent {
        case .africa: span = (80, 80)
        case .asia: span = (115, 75)
        case .europe: span = (55, 40)
        case .northAmerica: span = (115, 70)
        case .oceania: span = (75, 55)
        case .southAmerica: span = (60, 75)
        case .ocean: span = (360, 180)
        case .dreamland: span = (40, 40)
        }
        return camera(x: preset.x, y: preset.y, spanX: span.x, spanY: span.y, size: size)
    }

    static func camera(for shape: MapShape, size: CGSize) -> MapCamera {
        camera(x: Double(shape.center.x), y: Double(shape.center.y),
               spanX: max(Double(shape.largest.width) * 2, 24),
               spanY: max(Double(shape.largest.height) * 2, 24),
               size: size)
    }
}
