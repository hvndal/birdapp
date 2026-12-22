import Foundation

/// How close you are to one critter. Grows as you listen and guess.
enum FriendLevel: Int, Comparable, CaseIterable, Sendable {
    case unmet, heard, learned, friend

    static func < (lhs: FriendLevel, rhs: FriendLevel) -> Bool { lhs.rawValue < rhs.rawValue }
}

struct CritterRecord: Codable, Equatable, Sendable {
    var metOn: Date
    var listens: Int
    var correctGuesses: Int

    var level: FriendLevel {
        if correctGuesses >= 5 && listens >= 3 { return .friend }
        if correctGuesses >= 2 { return .learned }
        return .heard
    }
}

/// The player's collection. A critter is collected only after a proper listen.
struct SoundBook: Codable, Equatable, Sendable {
    private(set) var records: [String: CritterRecord] = [:]

    func record(for id: String) -> CritterRecord? { records[id] }
    func level(for id: String) -> FriendLevel { records[id]?.level ?? .unmet }
    func has(_ id: String) -> Bool { records[id] != nil }
    var count: Int { records.count }

    /// Returns true when this listen added a brand-new critter.
    @discardableResult
    mutating func finishedListening(to id: String, on date: Date = Date()) -> Bool {
        if records[id] != nil {
            records[id]?.listens += 1
            return false
        }
        records[id] = CritterRecord(metOn: date, listens: 1, correctGuesses: 0)
        return true
    }

    /// Guessing only levels up critters you have already collected.
    mutating func guessedRight(_ id: String) {
        records[id]?.correctGuesses += 1
    }

    /// (collected, total) for a set of sounds.
    func progress(in sounds: [SoundItem]) -> (collected: Int, total: Int) {
        (sounds.filter { records[$0.id] != nil }.count, sounds.count)
    }
}

/// When a listen counts. Field recordings can run for minutes, so 20 seconds is enough.
enum CollectRule {
    static let longClipSeconds = 20.0

    static func reached(elapsed: Double, duration: Double?) -> Bool {
        var needed = longClipSeconds
        if let duration, duration.isFinite, duration > 0 {
            needed = min(longClipSeconds, max(duration - 0.5, 0.3))
        }
        return elapsed >= needed
    }
}

enum Flavor {
    /// Number of "mood" lines the app has translations for (keys mood.0 ... mood.7).
    static let moodCount = 8

    /// Stable across launches (Swift's hashValue is not).
    static func stableIndex(_ key: String, count: Int) -> Int {
        guard count > 0 else { return 0 }
        var hash: UInt64 = 1_469_598_103_934_665_603
        for byte in key.utf8 { hash = (hash ^ UInt64(byte)) &* 1_099_511_628_211 }
        return Int(hash % UInt64(count))
    }

    static func moodIndex(for item: SoundItem) -> Int {
        stableIndex(item.id, count: moodCount)
    }

    /// The same visitor all day, a different one tomorrow.
    static func todaysVisitor(from sounds: [SoundItem], on date: Date = Date(),
                              calendar: Calendar = .current) -> SoundItem? {
        guard !sounds.isEmpty else { return nil }
        let day = calendar.ordinality(of: .day, in: .era, for: date) ?? 0
        return sounds[abs(day) % sounds.count]
    }
}
