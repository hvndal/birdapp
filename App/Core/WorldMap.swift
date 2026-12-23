import Foundation

struct MapCountry: Codable, Identifiable, Equatable, Sendable {
    let code: String
    let name: String
    let continent: Continent
    let center: [Double]           // [lon, lat]
    let rings: [[[Double]]]        // outer rings of [lon, lat]
    var id: String { code }

    func contains(lon: Double, lat: Double) -> Bool {
        rings.contains { ring in
            var inside = false
            var j = ring.count - 1
            for i in 0..<ring.count {
                let a = ring[i], b = ring[j]
                if (a[1] > lat) != (b[1] > lat),
                   lon < (b[0] - a[0]) * (lat - a[1]) / (b[1] - a[1]) + a[0] {
                    inside.toggle()
                }
                j = i
            }
            return inside
        }
    }
}

struct WorldMap: Codable, Sendable {
    let countries: [MapCountry]

    static let empty = WorldMap(countries: [])

    static func decode(_ data: Data) -> WorldMap {
        (try? JSONDecoder().decode(WorldMap.self, from: data)) ?? .empty
    }

    static func load(bundle: Bundle = .main) -> WorldMap {
        guard let url = bundle.url(forResource: "world", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return .empty }
        return decode(data)
    }

    /// The countries in `codes`, continent by continent and west to east, so that
    /// swiping through them travels around the world.
    func tour(of codes: Set<String>) -> [MapCountry] {
        let order = Dictionary(uniqueKeysWithValues: Continent.allCases.enumerated().map { ($1, $0) })
        return countries.filter { codes.contains($0.code) }.sorted {
            let a = (order[$0.continent] ?? 0, $0.center.first ?? 0, $0.code)
            let b = (order[$1.continent] ?? 0, $1.center.first ?? 0, $1.code)
            return a < b
        }
    }

    func country(code: String) -> MapCountry? { countries.first { $0.code == code } }
    func country(lon: Double, lat: Double) -> MapCountry? { countries.first { $0.contains(lon: lon, lat: lat) } }
}

/// Pan and zoom over a flat (equirectangular) world measured in degrees:
/// x = lon + 180 (0...360), y = 90 - lat (0...180). At zoom 1 the map fills the view.
struct MapCamera: Equatable, Sendable {
    static let minZoom = 1.0
    static let maxZoom = 24.0

    var x: Double = 180
    var y: Double = 90
    var zoom: Double = 1

    static func mapX(lon: Double) -> Double { lon + 180 }
    static func mapY(lat: Double) -> Double { 90 - lat }

    /// Screen points per degree.
    func scale(width: Double, height: Double) -> Double {
        max(width / 360, height / 180) * zoom
    }

    func screen(lon: Double, lat: Double, width: Double, height: Double) -> (x: Double, y: Double) {
        let s = scale(width: width, height: height)
        return (width / 2 + (Self.mapX(lon: lon) - x) * s, height / 2 + (Self.mapY(lat: lat) - y) * s)
    }

    func coordinate(screenX: Double, screenY: Double, width: Double, height: Double) -> (lon: Double, lat: Double) {
        let s = scale(width: width, height: height)
        return (x + (screenX - width / 2) / s - 180, 90 - (y + (screenY - height / 2) / s))
    }

    /// Keeps the zoom in range and the view inside the map.
    func clamped(width: Double, height: Double) -> MapCamera {
        guard width > 0, height > 0 else { return self }
        var copy = self
        copy.zoom = min(max(zoom, Self.minZoom), Self.maxZoom)
        let s = copy.scale(width: width, height: height)
        let halfW = width / 2 / s, halfH = height / 2 / s
        copy.x = halfW >= 180 ? 180 : min(max(x, halfW), 360 - halfW)
        copy.y = halfH >= 90 ? 90 : min(max(y, halfH), 180 - halfH)
        return copy
    }

    static func focus(lon: Double, lat: Double, zoom: Double) -> MapCamera {
        MapCamera(x: mapX(lon: lon), y: mapY(lat: lat), zoom: zoom)
    }

    /// A good starting view for each part of the world.
    static func preset(_ continent: Continent) -> MapCamera {
        switch continent {
        case .africa: focus(lon: 18, lat: 2, zoom: 2.2)
        case .asia: focus(lon: 95, lat: 30, zoom: 1.8)
        case .europe: focus(lon: 14, lat: 52, zoom: 3.8)
        case .northAmerica: focus(lon: -98, lat: 45, zoom: 1.9)
        case .oceania: focus(lon: 145, lat: -28, zoom: 2.6)
        case .southAmerica: focus(lon: -62, lat: -20, zoom: 2.1)
        case .ocean: focus(lon: -30, lat: 0, zoom: 1)
        case .dreamland: focus(lon: -130, lat: -40, zoom: 3)
        }
    }
}
