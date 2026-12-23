/// Somewhere on the map you can open.
enum MapPlace: Hashable, Identifiable {
    case country(String)
    case region(Region)
    case sea
    case dreamland

    var id: String {
        switch self {
        case .country(let code): "country-" + code
        case .region(let region): "region-" + region.id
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
        case .region(let region): Regions.sounds(in: region, from: library.sounds)
        case .sea: library.sounds.filter { MapPlace.isAtSea($0) }
        case .dreamland: library.sounds(on: .dreamland)
        }
    }
}
