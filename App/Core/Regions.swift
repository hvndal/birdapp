import Foundation

/// A part of a country with its own history, such as Punjab.
struct Region: Codable, Identifiable, Hashable, Sendable {
    struct Moment: Codable, Hashable, Sendable {
        let when: String
        let text: String
    }

    let id: String
    let country: String
    let name: String
    let tagline: String
    let center: [Double]           // [lon, lat]
    let history: [Moment]
    let wildlife: String
    let sources: [String]
    let rings: [[[Double]]]

    func contains(lon: Double, lat: Double) -> Bool {
        MapCountry(code: country, name: name, continent: .asia, center: center, rings: rings)
            .contains(lon: lon, lat: lat)
    }

    /// Degrees across the biggest outline.
    var span: Double {
        guard let ring = rings.first, !ring.isEmpty else { return 8 }
        let lons = ring.map { $0[0] }, lats = ring.map { $0[1] }
        return max((lons.max() ?? 0) - (lons.min() ?? 0), (lats.max() ?? 0) - (lats.min() ?? 0))
    }
}

enum Regions {
    private struct File: Codable { let regions: [Region] }

    static func decode(_ data: Data) -> [Region] {
        (try? JSONDecoder().decode(File.self, from: data))?.regions ?? []
    }

    static func load(bundle: Bundle = .main) -> [Region] {
        guard let url = bundle.url(forResource: "regions", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [] }
        return decode(data)
    }

    /// The recordings made inside a region.
    static func sounds(in region: Region, from sounds: [SoundItem]) -> [SoundItem] {
        sounds.filter { item in
            guard let lon = item.lon, let lat = item.lat else { return false }
            return region.contains(lon: lon, lat: lat)
        }
    }
}

/// A country's short story, shown on its sheet.
struct CountryStory: Codable, Hashable, Sendable {
    let tagline: String
    let history: [Region.Moment]
    let wildlife: String
    let sources: [String]

    private struct File: Codable { let countries: [String: CountryStory] }

    static func decode(_ data: Data) -> [String: CountryStory] {
        (try? JSONDecoder().decode(File.self, from: data))?.countries ?? [:]
    }

    static func load(bundle: Bundle = .main) -> [String: CountryStory] {
        guard let url = bundle.url(forResource: "countries", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [:] }
        return decode(data)
    }
}
