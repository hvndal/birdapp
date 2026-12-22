import Foundation

struct MixTrack: Codable, Equatable, Identifiable, Sendable {
    let soundID: String
    var volume: Double
    var id: String { soundID }
}

/// "My night": a few voices looping together at their own volumes.
struct Mix: Codable, Equatable, Identifiable, Sendable {
    static let maxTracks = 4

    var id = UUID()
    var name = ""
    private(set) var tracks: [MixTrack] = []

    var isFull: Bool { tracks.count >= Self.maxTracks }

    @discardableResult
    mutating func add(_ soundID: String, volume: Double = 0.7) -> Bool {
        guard !isFull, !tracks.contains(where: { $0.soundID == soundID }) else { return false }
        tracks.append(MixTrack(soundID: soundID, volume: min(max(volume, 0), 1)))
        return true
    }

    mutating func remove(_ soundID: String) { tracks.removeAll { $0.soundID == soundID } }

    mutating func setVolume(_ volume: Double, for soundID: String) {
        guard let i = tracks.firstIndex(where: { $0.soundID == soundID }) else { return }
        tracks[i].volume = min(max(volume, 0), 1)
    }
}
