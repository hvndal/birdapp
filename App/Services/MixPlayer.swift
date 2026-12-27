import AVFoundation
import SwiftUI

/// Loops up to four voices together, each at its own volume.
@MainActor
final class MixPlayer: ObservableObject {
    @Published private(set) var mix = Mix()
    @Published private(set) var isPlaying = false
    @Published private(set) var sleepMinutes: Int?

    /// Called just before the mix starts, so single-sound playback can stop.
    var willPlay: (() -> Void)?

    private var voices: [String: (player: AVQueuePlayer, looper: AVPlayerLooper)] = [:]
    private var items: [String: SoundItem] = [:]
    private var sleepTask: Task<Void, Never>?

    init() {
        _ = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { [weak self] note in
            guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  AVAudioSession.InterruptionType(rawValue: raw) == .began else { return }
            Task { @MainActor in self?.pause() }
        }
        _ = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main
        ) { [weak self] note in
            guard let raw = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
                  AVAudioSession.RouteChangeReason(rawValue: raw) == .oldDeviceUnavailable else { return }
            Task { @MainActor in self?.pause() }
        }
    }

    /// The critters in the current mix, in order.
    var trackItems: [(item: SoundItem, volume: Double)] {
        mix.tracks.compactMap { track in items[track.soundID].map { ($0, track.volume) } }
    }

    /// Replaces the current mix. Tracks whose sound is missing or locked are left out.
    func load(_ saved: Mix, sounds: [SoundItem], entitlements: Entitlements) {
        // Not stop(): a running sleep timer must survive choosing another mix.
        pause()
        voices = [:]
        var copy = saved
        for track in saved.tracks {
            if let item = sounds.first(where: { $0.id == track.soundID }), entitlements.isUnlocked(item) {
                items[item.id] = item
            } else {
                copy.remove(track.soundID)
            }
        }
        mix = copy
    }

    @discardableResult
    func add(_ item: SoundItem) -> Bool {
        guard mix.add(item.id) else { return false }
        items[item.id] = item
        if isPlaying { startVoice(item.id) }
        return true
    }

    func remove(_ soundID: String) {
        mix.remove(soundID)
        voices[soundID]?.player.pause()
        voices[soundID] = nil
        if mix.tracks.isEmpty { pause() }
    }

    /// Reorders without touching what is playing.
    func move(_ soundID: String, to targetID: String) {
        mix.move(soundID, to: targetID)
    }

    /// Puts a removed voice back where it was, at its old volume.
    func restore(_ item: SoundItem, volume: Double, before targetID: String?) {
        guard add(item) else { return }
        setVolume(volume, for: item.id)
        if let targetID { move(item.id, to: targetID) }
    }

    func setVolume(_ volume: Double, for soundID: String) {
        mix.setVolume(volume, for: soundID)
        voices[soundID]?.player.volume = Float(volume)
    }

    func play() {
        guard !mix.tracks.isEmpty else { return }
        willPlay?()
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
        mix.tracks.forEach { startVoice($0.soundID) }
        isPlaying = true
    }

    func pause() {
        voices.values.forEach { $0.player.pause() }
        isPlaying = false
    }

    /// Stops and releases everything, keeping the list of tracks.
    func stop() {
        let wasPlaying = isPlaying
        pause()
        voices = [:]
        setSleepTimer(nil)
        if wasPlaying {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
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

    private func startVoice(_ soundID: String) {
        if voices[soundID] == nil {
            guard let url = items[soundID]?.playbackURL else { return }
            let player = AVQueuePlayer()
            let looper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(url: url))
            voices[soundID] = (player, looper)
        }
        let volume = mix.tracks.first { $0.soundID == soundID }?.volume ?? 0.7
        voices[soundID]?.player.volume = Float(volume)
        voices[soundID]?.player.play()
    }
}
