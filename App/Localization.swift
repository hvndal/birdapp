import Foundation

/// Looks up a string in Localizable.strings and fills in any %@ / %lld placeholders.
func L(_ key: String, _ args: CVarArg...) -> String {
    let format = NSLocalizedString(key, comment: "")
    return args.isEmpty ? format : String(format: format, locale: .current, arguments: args)
}

extension SoundCategory {
    /// Cozy place name shown big on screen.
    var habitat: String { L("habitat." + rawValue) }
    /// Plain category name shown under the habitat.
    var title: String { L("category." + rawValue) }
    var tagline: String { L("tagline." + rawValue) }
}

extension Continent {
    var title: String { L("continent." + rawValue) }
}

extension FriendLevel {
    var title: String {
        switch self {
        case .unmet: L("level.unmet")
        case .heard: L("level.heard")
        case .learned: L("level.learned")
        case .friend: L("level.friend")
        }
    }
}

extension RadioMood {
    var title: String { L("mood." + rawValue) }
}

extension TimeOfDay {
    var title: String { L("time." + rawValue) }
}

extension Flavor {
    static func mood(for item: SoundItem) -> String { L("flavor.\(moodIndex(for: item))") }
}

/// The country's name in the player's language.
func countryName(_ code: String) -> String {
    Locale.current.localizedString(forRegionCode: code) ?? code
}
