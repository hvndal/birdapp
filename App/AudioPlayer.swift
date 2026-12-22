import AVFoundation
import SwiftUI

@MainActor
final class AudioPlayer: ObservableObject {
    @Published private(set) var current: SoundItem?
    @Published private(set) var isPlaying = false
    @Published private(set) var failed = false

    /// Called when a sound plays all the way to the end.
    var onFinished: ((SoundItem) -> Void)?

    private var player: AVPlayer?
    private var endObserver: NSObjectProtocol?
    private var statusObservation: NSKeyValueObservation?

    private var failureObserver: NSObjectProtocol?
    private var sessionActive = false

    init() {
        // A phone call or Siri pauses the player; the UI must show that. Lives as long as the app.
        _ = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { [weak self] note in
            guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  AVAudioSession.InterruptionType(rawValue: raw) == .began else { return }
            Task { @MainActor in
                self?.player?.pause()
                self?.isPlaying = false
            }
        }
    }

    func toggle(_ item: SoundItem) {
        if current?.id == item.id, let player {
            if isPlaying { player.pause(); isPlaying = false }
            else { activateSession(); player.play(); isPlaying = true }
            return
        }
        play(item)
    }

    func play(_ item: SoundItem) {
        tearDown()
        failed = false
        activateSession()

        let playerItem = AVPlayerItem(url: item.audioURL)
        let newPlayer = AVPlayer(playerItem: playerItem)
        player = newPlayer
        current = item

        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime, object: playerItem, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.current?.id == item.id else { return }
                self.isPlaying = false
                self.player?.seek(to: .zero)
                self.onFinished?(item)
                self.deactivateSession()
            }
        }
        failureObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemFailedToPlayToEndTime, object: playerItem, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.current?.id == item.id else { return }
                self.failed = true
                self.isPlaying = false
                self.deactivateSession()
            }
        }
        statusObservation = playerItem.observe(\.status, options: [.new]) { [weak self] item, _ in
            if item.status == .failed {
                Task { @MainActor in
                    self?.failed = true
                    self?.isPlaying = false
                    self?.deactivateSession()
                }
            }
        }
        newPlayer.play()
        isPlaying = true
    }

    func stop() {
        tearDown()
        deactivateSession()
    }

    private func activateSession() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
        sessionActive = true
    }

    /// Lets other apps' audio resume.
    private func deactivateSession() {
        guard sessionActive else { return }
        sessionActive = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func tearDown() {
        player?.pause()
        player = nil
        statusObservation = nil
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        endObserver = nil
        if let failureObserver { NotificationCenter.default.removeObserver(failureObserver) }
        failureObserver = nil
        isPlaying = false
    }
}
