import CoreText
import Foundation

/// Registers the bundled OFL fonts at launch (no Info.plist entry needed).
enum Fonts {
    static func register() {
        for name in ["Sniglet-Regular", "Quicksand-Variable"] {
            guard let url = Bundle.main.url(forResource: name, withExtension: "ttf") else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}
