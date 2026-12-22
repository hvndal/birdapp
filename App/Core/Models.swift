import Foundation

/// The eight habitats. rawValue is what catalog.json stores, so don't rename cases.
enum SoundCategory: String, CaseIterable, Codable, Identifiable, Sendable {
    case birds, mammals, animals, insects, arachnids, frogs, ocean, fantasy

    var id: String { rawValue }

    /// Cozy place name shown big on screen.
    var habitat: String {
        switch self {
        case .birds: "Meadow"
        case .mammals: "Forest"
        case .animals: "Barnyard"
        case .insects: "Garden"
        case .arachnids: "Cobweb Nook"
        case .frogs: "Pond"
        case .ocean: "Shore"
        case .fantasy: "Dreamland"
        }
    }

    /// Plain category name shown under the habitat.
    var title: String {
        switch self {
        case .birds: "Birds"
        case .mammals: "Mammals"
        case .animals: "Animals"
        case .insects: "Insects"
        case .arachnids: "Arachnids"
        case .frogs: "Frogs"
        case .ocean: "Ocean"
        case .fantasy: "Fantasy"
        }
    }

    var tagline: String {
        switch self {
        case .birds: "Dawn chorus and night calls"
        case .mammals: "Howls, roars and squeaks"
        case .animals: "Farm, pets and friends"
        case .insects: "Buzz, chirp, drone"
        case .arachnids: "Eight legs, rare sounds"
        case .frogs: "Ribbits and peepers"
        case .ocean: "Whales, seals, splashes"
        case .fantasy: "Dragons and made-up things"
        }
    }
}

/// One playable recording. Everything needed for legal attribution is stored with it.
struct SoundItem: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let scientificName: String?
    let category: SoundCategory
    let audioURL: URL
    let license: String       // e.g. "CC BY 4.0", "CC0", "Public domain"
    let author: String
    let sourceURL: URL        // page where the recording lives
}

struct CatalogFile: Codable {
    var sounds: [SoundItem]
}

/// Only these licences may ever ship. Anything NC, ND, SA or unknown is rejected.
/// Mirrored by license_allowed() in tools/build_catalog.py.
enum LicensePolicy {
    static func isAllowed(_ license: String) -> Bool {
        let tokens = license.lowercased()
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .map(String.init)
        guard let first = tokens.first else { return false }
        if tokens.contains("nc") || tokens.contains("nd") || tokens.contains("sa") { return false }
        if first == "cc0" || first == "pd" { return true }
        if tokens.contains("public") && tokens.contains("domain") { return true }
        return tokens.count >= 2 && first == "cc" && tokens[1] == "by"
    }
}

enum CatalogLoader {
    /// Reads catalog.json from the bundle and drops anything the licence policy rejects.
    static func load(bundle: Bundle = .main) -> [SoundItem] {
        guard let url = bundle.url(forResource: "catalog", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [] }
        return decode(data)
    }

    static func decode(_ data: Data) -> [SoundItem] {
        guard let file = try? JSONDecoder().decode(CatalogFile.self, from: data) else { return [] }
        var seen = Set<String>()
        return file.sounds.filter { LicensePolicy.isAllowed($0.license) && seen.insert($0.id).inserted }
    }
}
