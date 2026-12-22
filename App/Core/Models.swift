import Foundation

/// The eight habitats. rawValue is what catalog.json stores, so don't rename cases.
enum SoundCategory: String, CaseIterable, Codable, Identifiable, Sendable {
    case birds, mammals, animals, insects, arachnids, frogs, ocean, fantasy

    var id: String { rawValue }
}

enum Continent: String, CaseIterable, Codable, Identifiable, Sendable {
    case africa, asia, europe
    case northAmerica = "north-america"
    case oceania
    case southAmerica = "south-america"
    case ocean, dreamland

    var id: String { rawValue }

    /// The six continents on the map that can also be bought one at a time.
    static let land: [Continent] = [.africa, .asia, .europe, .northAmerica, .oceania, .southAmerica]
}

/// `pass` critters need the World Pass or their continent pack.
enum Tier: String, Codable, Sendable { case free, pass }

enum TimeOfDay: String, CaseIterable, Codable, Sendable { case dawn, day, night }

struct Photo: Codable, Hashable, Sendable {
    let url: URL
    let license: String
    let author: String
    let sourceURL: URL
}

/// One playable recording. Everything needed for legal attribution is stored with it.
struct SoundItem: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let scientificName: String?
    let category: SoundCategory
    let audioURL: URL                 // https, or "bundle:file.m4a" for sounds shipped in the app
    let license: String               // e.g. "CC BY 4.0", "CC0", "Public domain"
    let author: String
    let sourceURL: URL                // page where the recording lives
    var licenseURL: URL? = nil        // licence deed; CC BY requires a link to it
    var originalTitle: String? = nil  // the work's title as its author published it
    var taxonId: Int? = nil
    var names: [String: String] = [:] // common names by language code
    var continent: Continent? = nil
    var country: String? = nil        // ISO 3166-1 alpha-2
    var lat: Double? = nil
    var lon: Double? = nil
    var timeOfDay: TimeOfDay? = nil
    var tier: Tier = .free
    var photo: Photo? = nil
}

extension SoundItem {
    private enum Key: String, CodingKey {
        case id, name, scientificName, category, audioURL, license, author, sourceURL, licenseURL,
             originalTitle, taxonId, names, continent, country, lat, lon, timeOfDay, tier, photo
    }

    // In an extension so the memberwise initializer survives.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        scientificName = try c.decodeIfPresent(String.self, forKey: .scientificName)
        category = try c.decode(SoundCategory.self, forKey: .category)
        audioURL = try c.decode(URL.self, forKey: .audioURL)
        license = try c.decode(String.self, forKey: .license)
        author = try c.decode(String.self, forKey: .author)
        sourceURL = try c.decode(URL.self, forKey: .sourceURL)
        licenseURL = try c.decodeIfPresent(URL.self, forKey: .licenseURL)
        originalTitle = try c.decodeIfPresent(String.self, forKey: .originalTitle)
        taxonId = try c.decodeIfPresent(Int.self, forKey: .taxonId)
        names = try c.decodeIfPresent([String: String].self, forKey: .names) ?? [:]
        continent = try c.decodeIfPresent(Continent.self, forKey: .continent)
        country = try c.decodeIfPresent(String.self, forKey: .country)
        lat = try c.decodeIfPresent(Double.self, forKey: .lat)
        lon = try c.decodeIfPresent(Double.self, forKey: .lon)
        timeOfDay = try c.decodeIfPresent(TimeOfDay.self, forKey: .timeOfDay)
        tier = try c.decodeIfPresent(Tier.self, forKey: .tier) ?? .free
        photo = try c.decodeIfPresent(Photo.self, forKey: .photo)
    }

    /// Common name in the player's language, falling back to English.
    func displayName(language: String) -> String {
        for code in LanguageMatch.candidates(for: language) {
            if let value = names[code], !value.isEmpty { return value }
        }
        return name
    }
}

enum LanguageMatch {
    /// "zh-Hant-TW" -> ["zh-Hant-TW", "zh-Hant"], "es-MX" -> ["es-MX", "es"], "no" -> ["nb"].
    static func candidates(for language: String) -> [String] {
        let parts = language.replacingOccurrences(of: "_", with: "-").split(separator: "-").map(String.init)
        guard let base = parts.first else { return [] }
        if base == "en" { return [] }
        if base == "zh" {
            let traditional = parts.contains("Hant") ||
                (!parts.contains("Hans") && !Set(parts).isDisjoint(with: ["TW", "HK", "MO"]))
            return [traditional ? "zh-Hant" : "zh-Hans"]
        }
        if base == "no" || base == "nb" || base == "nn" { return ["nb"] }
        if base == "iw" { return ["he"] }
        if base == "pt" { return [parts.joined(separator: "-"), "pt-BR", "pt"] }
        return parts.count > 1 ? [parts.joined(separator: "-"), base] : [base]
    }
}

/// Only these licences may ever ship. Anything NC, ND, SA or unknown is rejected.
/// Mirrored by license_allowed() in tools/build_inat_catalog.py.
enum LicensePolicy {
    static func isAllowed(_ license: String) -> Bool {
        license.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// Only these may sit behind the paywall: nothing is owed to anyone for them.
    static func isPublicDomain(_ license: String) -> Bool {
        license.range(of: publicDomainPattern, options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// The whole string must match. Country-limited "PD-US" and spelled-out restrictions do not.
    private static let pattern =
        #"\A(cc0([ -]1\.0)?|public domain|pd|cc[ -]by[ -][1-4]\.[0-9]([ -](?!nc|nd|sa)([a-z]{2}|igo|scotland))?)\z"#
    private static let publicDomainPattern = #"\A(cc0([ -]1\.0)?|public domain|pd)\z"#
}

/// Lets one malformed entry be skipped instead of emptying the whole app.
private struct Lossy<Value: Decodable>: Decodable {
    let value: Value?
    init(from decoder: Decoder) throws { value = try? Value(from: decoder) }
}

private struct CatalogFile: Decodable {
    let sounds: [Lossy<SoundItem>]
}

enum CatalogLoader {
    /// catalog.json holds real recordings, dreamland.json the original made-up creatures.
    static func load(bundle: Bundle = .main) -> [SoundItem] {
        var seen = Set<String>()
        var all: [SoundItem] = []
        for resource in ["catalog", "dreamland"] {
            guard let url = bundle.url(forResource: resource, withExtension: "json"),
                  let data = try? Data(contentsOf: url) else { continue }
            all += decode(data).filter { seen.insert($0.id).inserted }
        }
        return all
    }

    /// Applies the licence rules again at load time, whatever the file claims.
    static func decode(_ data: Data) -> [SoundItem] {
        guard let file = try? JSONDecoder().decode(CatalogFile.self, from: data) else { return [] }
        var seen = Set<String>()
        return file.sounds.compactMap(\.value).compactMap { item in
            guard LicensePolicy.isAllowed(item.license), seen.insert(item.id).inserted else { return nil }
            var checked = item
            if checked.tier == .pass && !LicensePolicy.isPublicDomain(checked.license) { checked.tier = .free }
            if let photo = checked.photo, !LicensePolicy.isAllowed(photo.license) { checked.photo = nil }
            return checked
        }
    }
}
