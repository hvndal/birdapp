import Foundation

/// Fog of war. 0 is thick fog, 1 is clear.
struct Exploration: Codable, Equatable, Sendable {
    static let crittersToRevealDreamland = 10

    var homeCountry: String? = nil
    private(set) var lit: Set<String> = []

    mutating func light(_ code: String) { lit.insert(code) }

    func isCleared(_ code: String) -> Bool { code == homeCountry || lit.contains(code) }

    /// Clarity for every country in `countries`, keyed by ISO code.
    /// A country with critters clears as you meet them (half clear after the first).
    /// A country without any clears as you explore the rest of its continent.
    func clarity(countries: [MapCountry], sounds: [SoundItem], book: SoundBook) -> [String: Double] {
        var total: [String: Int] = [:], met: [String: Int] = [:]
        var continentTotal: [Continent: Int] = [:], continentMet: [Continent: Int] = [:]
        for sound in sounds {
            let collected = book.has(sound.id) ? 1 : 0
            if let code = sound.country {
                total[code, default: 0] += 1
                met[code, default: 0] += collected
            }
            if let continent = sound.continent {
                continentTotal[continent, default: 0] += 1
                continentMet[continent, default: 0] += collected
            }
        }
        var result: [String: Double] = [:]
        for country in countries {
            let code = country.code
            if isCleared(code) {
                result[code] = 1
            } else if let count = total[code], count > 0 {
                let collected = met[code] ?? 0
                result[code] = collected == 0 ? 0 : max(0.5, Double(collected) / Double(count))
            } else {
                let all = continentTotal[country.continent] ?? 0
                let got = continentMet[country.continent] ?? 0
                result[code] = all == 0 ? 0 : min(1, Double(got) / Double(all) * 3)
            }
        }
        return result
    }

    static func dreamlandRevealed(book: SoundBook) -> Bool { book.count >= crittersToRevealDreamland }
}

struct PassportStamp: Equatable, Identifiable, Sendable {
    let id: String          // continent rawValue or ISO country code
    let collected: Int
    let total: Int
    var isComplete: Bool { total > 0 && collected == total }
}

enum Passport {
    static func continents(sounds: [SoundItem], book: SoundBook) -> [PassportStamp] {
        Continent.allCases.compactMap { continent in
            let here = sounds.filter { $0.continent == continent }
            guard !here.isEmpty else { return nil }
            let progress = book.progress(in: here)
            return PassportStamp(id: continent.rawValue, collected: progress.collected, total: progress.total)
        }
    }

    /// Countries you have visited, meaning met at least one critter there.
    static func countries(sounds: [SoundItem], book: SoundBook) -> [PassportStamp] {
        Dictionary(grouping: sounds.filter { $0.country != nil }, by: { $0.country! })
            .compactMap { code, here in
                let progress = book.progress(in: here)
                guard progress.collected > 0 else { return nil }
                return PassportStamp(id: code, collected: progress.collected, total: progress.total)
            }
            .sorted { $0.collected != $1.collected ? $0.collected > $1.collected : $0.id < $1.id }
    }
}
