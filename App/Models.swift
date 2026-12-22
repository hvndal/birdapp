import SwiftUI

/// Home-screen categories. Order here is the order on screen.
enum SoundCategory: String, CaseIterable, Codable, Identifiable {
    case birds, mammals, animals, insects, arachnids, frogs, ocean, fantasy

    var id: String { rawValue }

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
        case .birds: "Dawn chorus & night calls"
        case .mammals: "Howls, roars and squeaks"
        case .animals: "Farm, pets & friends"
        case .insects: "Buzz, chirp, drone"
        case .arachnids: "Eight legs, rare sounds"
        case .frogs: "Ribbits and peepers"
        case .ocean: "Whales, seals, splashes"
        case .fantasy: "Dragons & made-up things"
        }
    }

    var emoji: String {
        switch self {
        case .birds: "🐦"
        case .mammals: "🦊"
        case .animals: "🐄"
        case .insects: "🦗"
        case .arachnids: "🕷️"
        case .frogs: "🐸"
        case .ocean: "🐋"
        case .fantasy: "🐉"
        }
    }

    /// Two or three colours used for the card and its wave.
    var colors: [Color] {
        switch self {
        case .birds: [.cyan, .blue, .indigo]
        case .mammals: [.orange, .red, .pink]
        case .animals: [.yellow, .orange, .brown]
        case .insects: [.green, .mint, .yellow]
        case .arachnids: [.purple, .indigo, .pink]
        case .frogs: [.mint, .green, .teal]
        case .ocean: [.teal, .blue, .cyan]
        case .fantasy: [.pink, .purple, .orange]
        }
    }
}

/// One playable recording. Everything needed for legal attribution is stored with it.
struct SoundItem: Codable, Identifiable, Hashable {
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
enum LicensePolicy {
    static func isAllowed(_ license: String) -> Bool {
        let tokens = license.lowercased()
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .map(String.init)
        if tokens.isEmpty { return false }
        if tokens.contains("nc") || tokens.contains("nd") || tokens.contains("sa") { return false }
        if tokens.first == "cc0" { return true }
        if tokens.contains("public") && tokens.contains("domain") { return true }
        if tokens == ["pd"] || tokens.first == "pd" { return true }
        if tokens.count >= 2 && tokens[0] == "cc" && tokens[1] == "by" { return true }
        return false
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
        return file.sounds.filter { LicensePolicy.isAllowed($0.license) }
    }
}
