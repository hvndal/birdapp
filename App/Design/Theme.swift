import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }

    private static func adaptive(light: UInt32, dark: UInt32) -> Color {
        Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(Color(hex: dark)) : UIColor(Color(hex: light)) })
    }

    static let cream = adaptive(light: 0xFFF6E5, dark: 0x231C33)
    static let paper = adaptive(light: 0xFFFDF7, dark: 0x322847)
    static let ink = adaptive(light: 0x3A2E2A, dark: 0xFFF1DC)
    /// Text and control tint: readable on cream and paper. Matches the AccentColor asset.
    static let terracotta = adaptive(light: 0xA8461F, dark: 0xFFB347)
    static let plum = Color(hex: 0x3B2F5C)
    static let sunrise = Color(hex: 0xFFB347)
    static let peach = Color(hex: 0xFF8A7A)
    static let moss = Color(hex: 0x6BAA75)
    static let sky = Color(hex: 0x7EC8E3)
}

extension SoundCategory {
    /// Three warm colours for the habitat's card, art and waves.
    var colors: [Color] {
        switch self {
        case .birds: [Color(hex: 0x7EC8E3), Color(hex: 0x5AA9D6), Color(hex: 0x3F7FBF)]
        case .mammals: [Color(hex: 0xE08E54), Color(hex: 0xB9623C), Color(hex: 0x7C4A32)]
        case .animals: [Color(hex: 0xFFB347), Color(hex: 0xF08A3E), Color(hex: 0xD9663A)]
        case .insects: [Color(hex: 0xA8CF6A), Color(hex: 0x6BAA75), Color(hex: 0x3F8262)]
        case .arachnids: [Color(hex: 0x9C88C9), Color(hex: 0x6E5A9E), Color(hex: 0x3B2F5C)]
        case .frogs: [Color(hex: 0x7FD1AE), Color(hex: 0x4BAE93), Color(hex: 0x2F7D74)]
        case .ocean: [Color(hex: 0x63C5C9), Color(hex: 0x3596A8), Color(hex: 0x24607F)]
        case .fantasy: [Color(hex: 0xFF9FB2), Color(hex: 0xC77DC9), Color(hex: 0x7A5BB0)]
        }
    }
}

extension SoundCategory {
    /// For glyphs and strokes on cream or paper: the deep shade in light mode, the pale one in dark.
    var foreground: Color {
        Color(UIColor { UIColor(colors[$0.userInterfaceStyle == .dark ? 0 : 2]) })
    }
}

extension Font {
    /// Display face (Sniglet) and body face (Quicksand). Both scale with Dynamic Type.
    /// If the font files are missing, iOS falls back to the system font.
    static func display(_ size: CGFloat, relativeTo style: Font.TextStyle = .title) -> Font {
        .custom("Sniglet-Regular", size: size, relativeTo: style)
    }

    static func cozy(_ size: CGFloat = 17, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom("Quicksand", size: size, relativeTo: style).weight(.medium)
    }
}

private struct PaperCard: ViewModifier {
    var radius: CGFloat
    func body(content: Content) -> some View {
        content
            .background(Color.paper, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .shadow(color: .black.opacity(0.10), radius: 10, y: 5)
    }
}

extension View {
    func paperCard(radius: CGFloat = 24) -> some View { modifier(PaperCard(radius: radius)) }
}
