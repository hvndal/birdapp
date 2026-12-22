import Foundation

enum Station: Hashable, Sendable {
    case everywhere
    case continent(Continent)
    case habitat(SoundCategory)
    case country(String)

    func includes(_ item: SoundItem) -> Bool {
        switch self {
        case .everywhere: true
        case .continent(let c): item.continent == c
        case .habitat(let h): item.category == h
        case .country(let code): item.country == code
        }
    }
}

enum RadioMood: String, CaseIterable, Identifiable, Sendable {
    case any, dawn, night
    var id: String { rawValue }

    func includes(_ item: SoundItem) -> Bool {
        switch self {
        case .any: true
        case .dawn: item.timeOfDay == .dawn
        case .night: item.timeOfDay == .night
        }
    }
}

struct RadioQueue: Equatable, Sendable {
    static let minimumTracks = 3

    private(set) var items: [SoundItem] = []
    private(set) var index = 0

    var current: SoundItem? { items.indices.contains(index) ? items[index] : nil }

    mutating func next() {
        guard !items.isEmpty else { return }
        index = (index + 1) % items.count
    }

    mutating func previous() {
        guard !items.isEmpty else { return }
        index = (index + items.count - 1) % items.count
    }

    static func playable(_ station: Station, mood: RadioMood, from sounds: [SoundItem],
                         entitlements: Entitlements) -> [SoundItem] {
        sounds.filter { station.includes($0) && mood.includes($0) && entitlements.isUnlocked($0) }
    }

    /// A shuffled station of critters the player is allowed to hear, or nil if too few.
    static func tune(_ station: Station, mood: RadioMood, from sounds: [SoundItem],
                     entitlements: Entitlements) -> RadioQueue? {
        let pool = playable(station, mood: mood, from: sounds, entitlements: entitlements)
        guard pool.count >= minimumTracks else { return nil }
        return RadioQueue(items: pool.shuffled())
    }
}
