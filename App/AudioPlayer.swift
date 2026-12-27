import AVFoundation
import SwiftUI

/// Whether hearing a sound counts towards the Sound Book.
enum ListenMode {
    case collect   // the normal case: collect and celebrate
    case quiet     // radio: collect without interrupting
    case secret    // quiz and flip cards: never give the answer away
}

extension SoundItem {
    /// "bundle:x.m4a" means a file shipped inside the app.
    var playbackURL: URL? {
        guard audioURL.scheme == "bundle" else { return audioURL }
        let name = String(audioURL.absoluteString.dropFirst("bundle:".count)) as NSString
        return Bundle.main.url(forResource: name.deletingPathExtension, withExtension: name.pathExtension)
    }
}

@MainActor
final class AudioPlayer: ObservableObject {
    @Published private(set) var current: SoundItem?
    @Published private(set) var isPlaying = false
    @Published private(set) var failed = false
    /// Asked to play, but the recording has not arrived yet.
    @Published private(set) var isLoading = false

    /// Called once per play, when enough has been heard (see `CollectRule`).
    var onCollect: ((SoundItem, _ celebrate: Bool) -> Void)?
    /// Called just before anything starts, so other audio can stop.
    var willPlay: (() -> Void)?

    private var player: AVPlayer?
    private var observers: [NSObjectProtocol] = []
    private var statusObservation: NSKeyValueObservation?
    private var timeObserver: Any?
    private var waitObservation: NSKeyValueObservation?
    private var onEnded: (() -> Void)?
    private var onFailed: (() -> Void)?
    private var sessionActive = false
    /// The clip has played to the end, so the next tap starts a new listen.
    private var ended = false

    init() {
        // A phone call or Siri pauses the player; the UI must show that. Lives as long as the app.
        _ = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { [weak self] note in
            guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  AVAudioSession.InterruptionType(rawValue: raw) == .began else { return }
            Task { @MainActor in self?.pause() }
        }
        // So does unplugging headphones or losing Bluetooth.
        _ = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main
        ) { [weak self] note in
            guard let raw = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
                  AVAudioSession.RouteChangeReason(rawValue: raw) == .oldDeviceUnavailable else { return }
            Task { @MainActor in self?.pause() }
        }
    }

    func toggle(_ item: SoundItem, mode: ListenMode = .collect) {
        if current?.id == item.id, let player, !failed, !ended {
            if isPlaying { pause() } else {
                willPlay?()
                activateSession()
                player.play()
                isPlaying = true
            }
            return
        }
        play(item, mode: mode)
    }

    func pause() {
        player?.pause()
        isPlaying = false
        isLoading = false
    }

    func play(_ item: SoundItem, mode: ListenMode = .collect,
              onEnded: (() -> Void)? = nil, onFailed: (() -> Void)? = nil) {
        tearDown()
        willPlay?()
        current = item
        failed = false
        self.onEnded = onEnded
        self.onFailed = onFailed

        guard let url = item.playbackURL else { return fail(item) }
        activateSession()
        let playerItem = AVPlayerItem(url: url)
        let newPlayer = AVPlayer(playerItem: playerItem)
        player = newPlayer

        var collected = mode == .secret
        timeObserver = newPlayer.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.25, preferredTimescale: 600), queue: .main
        ) { [weak self, weak playerItem] time in
            MainActor.assumeIsolated {
                guard let self, let playerItem, !collected, self.current?.id == item.id,
                      CollectRule.reached(elapsed: time.seconds, duration: playerItem.duration.seconds)
                else { return }
                collected = true
                self.onCollect?(item, mode == .collect)
            }
        }
        observe(.AVPlayerItemDidPlayToEndTime, playerItem) { [weak self] in
            guard let self, self.current?.id == item.id else { return }
            // Before onEnded, which may start the next clip and reset this.
            self.ended = true
            // Very short clips can end between two ticks of the time observer.
            if !collected { collected = true; self.onCollect?(item, mode == .collect) }
            self.isPlaying = false
            self.player?.seek(to: .zero)
            if let next = self.onEnded { next() } else { self.deactivateSession() }
        }
        observe(.AVPlayerItemFailedToPlayToEndTime, playerItem) { [weak self] in
            self?.fail(item)
        }
        statusObservation = playerItem.observe(\.status, options: [.new]) { [weak self] observed, _ in
            guard observed.status == .failed else { return }
            Task { @MainActor in self?.fail(item) }
        }
        waitObservation = newPlayer.observe(\.timeControlStatus, options: [.new]) { [weak self] observed, _ in
            let waiting = observed.timeControlStatus == .waitingToPlayAtSpecifiedRate
            Task { @MainActor in
                guard let self, self.player === observed, !self.failed else { return }
                self.isLoading = waiting
            }
        }
        isLoading = true
        newPlayer.play()
        isPlaying = true
    }

    func stop() {
        tearDown()
        current = nil
        deactivateSession()
    }

    private func fail(_ item: SoundItem) {
        guard current?.id == item.id, !failed else { return }
        failed = true
        isPlaying = false
        isLoading = false
        if let next = onFailed { next() } else { deactivateSession() }
    }

    private func observe(_ name: Notification.Name, _ object: AVPlayerItem,
                         _ action: @escaping @MainActor () -> Void) {
        observers.append(NotificationCenter.default.addObserver(forName: name, object: object, queue: .main) { _ in
            MainActor.assumeIsolated { action() }
        })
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
        if let timeObserver { player?.removeTimeObserver(timeObserver) }
        timeObserver = nil
        player?.pause()
        player = nil
        statusObservation = nil
        waitObservation = nil
        isLoading = false
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        onEnded = nil
        onFailed = nil
        ended = false
        isPlaying = false
    }
}
