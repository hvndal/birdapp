import SwiftUI

/// Plays a shuffled station, one critter after another, until stopped or the sleep timer ends.
@MainActor
final class RadioController: ObservableObject {
    @Published private(set) var station: Station?
    @Published private(set) var mood: RadioMood = .any
    @Published private(set) var queue: RadioQueue?
    /// Minutes chosen for the sleep timer, or nil when it is off.
    @Published private(set) var sleepMinutes: Int?

    private let player: AudioPlayer
    private var failures = 0
    private var sleepTask: Task<Void, Never>?

    init(player: AudioPlayer) { self.player = player }

    var current: SoundItem? { queue?.current }

    /// True while the radio is what the player is playing (other screens can take over).
    var isOnAir: Bool { current != nil && player.current?.id == current?.id }

    /// Returns false when the station has too few critters for this mood.
    @discardableResult
    func start(_ station: Station, mood: RadioMood, sounds: [SoundItem], entitlements: Entitlements) -> Bool {
        guard let queue = RadioQueue.tune(station, mood: mood, from: sounds, entitlements: entitlements) else {
            return false
        }
        self.station = station
        self.mood = mood
        self.queue = queue
        failures = 0
        playCurrent()
        return true
    }

    func togglePause() {
        guard let current else { return }
        if isOnAir, !player.failed {
            player.toggle(current, mode: .quiet)
        } else {
            failures = 0
            playCurrent()
        }
    }

    func next() {
        failures = 0
        advance()
    }

    func previous() {
        failures = 0
        queue?.previous()
        playCurrent()
    }

    func stop() {
        if isOnAir { player.stop() }
        queue = nil
        station = nil
        setSleepTimer(nil)
    }

    func setSleepTimer(_ minutes: Int?) {
        sleepTask?.cancel()
        sleepTask = nil
        sleepMinutes = minutes
        guard let minutes else { return }
        sleepTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(minutes * 60))
            if !Task.isCancelled { self?.stop() }
        }
    }

    /// Moves on without forgetting how many tracks in a row have failed.
    private func advance() {
        queue?.next()
        playCurrent()
    }

    private func playCurrent() {
        guard let item = current else { return }
        player.play(item, mode: .quiet,
                    onEnded: { [weak self] in self?.next() },
                    onFailed: { [weak self] in
                        guard let self else { return }
                        // Skip a broken track, but don't spin forever when offline.
                        self.failures += 1
                        if self.failures < 3 { self.advance() }
                    })
        objectWillChange.send()
    }
}
