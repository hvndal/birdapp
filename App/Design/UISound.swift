import AudioToolbox
import Foundation

/// Short interface sounds, made by tools/make_ui_sounds.py. They are played as system sounds, so they
/// follow the ringer switch, mix with other audio and never interrupt a recording. They stay silent
/// while an animal can be heard, and Settings can turn them off.
@MainActor
enum UISound: String {
    case tap, tab, flip, collect, right, wrong, remove, undo, travel, drop

    static let settingKey = "wildear.uiSounds"

    /// Set once at launch: true while a recording, the radio or a mix is playing.
    static var isHushed: () -> Bool = { false }

    private static var loaded: [UISound: SystemSoundID] = [:]

    private static var isOn: Bool {
        UserDefaults.standard.object(forKey: settingKey) as? Bool ?? true
    }

    func play() {
        guard Self.isOn, !Self.isHushed(), let id = soundID else { return }
        AudioServicesPlaySystemSound(id)
    }

    /// For a sound that should follow something else, such as the end of a recording.
    func play(after delay: Duration) {
        Task {
            try? await Task.sleep(for: delay)
            play()
        }
    }

    private var soundID: SystemSoundID? {
        if let id = Self.loaded[self] { return id }
        guard let url = Bundle.main.url(forResource: "ui_\(rawValue)", withExtension: "wav") else { return nil }
        var id: SystemSoundID = 0
        guard AudioServicesCreateSystemSoundID(url as CFURL, &id) == kAudioServicesNoError else { return nil }
        Self.loaded[self] = id
        return id
    }
}
