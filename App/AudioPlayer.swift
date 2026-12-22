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

    func toggle(_ item: SoundItem) {
        if current?.id == item.id, let player {
            if isPlaying { player.pause(); isPlaying = false }
            else { player.play(); isPlaying = true }
            return
        }
        play(item)
    }

    func play(_ item: SoundItem) {
        stop()
        failed = false
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)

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
            }
        }
        statusObservation = playerItem.observe(\.status, options: [.new]) { [weak self] item, _ in
            if item.status == .failed {
                Task { @MainActor in
                    self?.failed = true
                    self?.isPlaying = false
                }
            }
        }
        newPlayer.play()
        isPlaying = true
    }

    func stop() {
        player?.pause()
        player = nil
        statusObservation = nil
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        endObserver = nil
        isPlaying = false
    }
}
