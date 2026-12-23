import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }

    // The app is one night-time storybook world in every system setting, so no colour adapts.
    /// The face of a game box. Text on it is `ink`.
    static let cream = Color(hex: 0xFFF0D6)
    static let paper = Color(hex: 0xFFF0D6)
    /// Text and borders on cream boxes. Never put it straight on the night sky.
    static let ink = Color(hex: 0x2E2444)
    /// Text that sits straight on the night sky.
    static let onSky = Color(hex: 0xFFF0D6)
    /// The inner ring of a game box.
    static let tan = Color(hex: 0xE7C48F)
    /// A box for something not met yet.
    static let foggy = Color(hex: 0xCFC3E0)
    static let nightTop = Color(hex: 0x1B1A3A)
    static let nightBottom = Color(hex: 0x2E2752)
    static let hud = Color(hex: 0x8FF7FF)
    /// Tint and accent text on cream boxes only.
    static let terracotta = Color(hex: 0xA8461F)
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
    /// For glyphs and strokes on cream boxes. On the night sky use `colors[0]`.
    var foreground: Color { colors[2] }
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

/// The game box: cream face, ink border, tan inner ring and a hard drop shadow.
/// Everything inside is drawn as dark-on-light, whatever surrounds the box.
private struct PaperCard: ViewModifier {
    var radius: CGFloat

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .foregroundStyle(Color.ink)
            .tint(Color.terracotta)
            .environment(\.colorScheme, .light)
            .background {
                shape.fill(Color.paper)
                    .background { shape.fill(Color.black.opacity(0.35)).offset(y: 5) }
            }
            // On top, so that pictures reaching the edge stay inside the frame.
            .overlay {
                ZStack {
                    shape.inset(by: 3).strokeBorder(Color.tan, lineWidth: 3)
                    shape.strokeBorder(Color.ink, lineWidth: 3)
                }
                .allowsHitTesting(false)
            }
    }
}

/// The face of a button: a flat colour (gold by default) with the box's border and shadow.
private struct GameFace<Face: InsettableShape>: ViewModifier {
    var fill: Color
    var shape: Face

    func body(content: Content) -> some View {
        content
            .foregroundStyle(Color.ink)
            .background {
                shape.fill(fill)
                    .overlay { shape.strokeBorder(Color.ink, lineWidth: 3) }
                    .background { shape.fill(Color.black.opacity(0.35)).offset(y: 4) }
            }
            .contentShape(shape)
    }
}

/// Deep indigo with a fixed scatter of stars.
private struct NightSky: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color.nightTop, Color.nightBottom], startPoint: .top, endPoint: .bottom)
            Canvas { context, size in
                for index in 0..<90 {
                    // A fixed pattern, so the stars never jump when the view is redrawn.
                    let x = CGFloat((index * 7919 + 131) % 1009) / 1009 * size.width
                    let y = CGFloat((index * 3571 + 57) % 997) / 997 * size.height
                    let side: CGFloat = index % 11 == 0 ? 2.5 : 1.5
                    let color: Color = index % 9 == 0 ? Color.hud : Color.onSky
                    context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: side, height: side)),
                                 with: .color(color.opacity(index % 4 == 0 ? 0.7 : 0.35)))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Still, one-pixel scanlines. Drawn once, never animated.
private struct Scanlines: View {
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        Canvas { context, size in
            let pixel: CGFloat = 1 / max(displayScale, 1)
            var lines = Path()
            var y: CGFloat = 0
            while y < size.height {
                lines.addRect(CGRect(x: 0, y: y, width: size.width, height: pixel))
                y += pixel * 3
            }
            context.fill(lines, with: .color(Color.black.opacity(0.10)))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// What every window-like surface needs: the app itself and each sheet or cover.
private struct GameScreen: ViewModifier {
    @AppStorage("wildear.crt") private var crt = true

    func body(content: Content) -> some View {
        content
            .overlay {
                if crt {
                    Scanlines().ignoresSafeArea()
                }
            }
            .preferredColorScheme(.dark)
    }
}

extension View {
    func paperCard(radius: CGFloat = 24) -> some View { modifier(PaperCard(radius: radius)) }

    func gameFace<Face: InsettableShape>(_ fill: Color = Color.sunrise, in shape: Face) -> some View {
        modifier(GameFace(fill: fill, shape: shape))
    }

    /// The starry background of a screen. Text left unstyled on it turns light.
    func nightSky() -> some View {
        foregroundStyle(Color.onSky)
            .background { NightSky().ignoresSafeArea() }
    }

    /// A List or Form row drawn as part of a cream box. Put it on rows, not on a whole Section.
    func gameRow() -> some View {
        foregroundStyle(Color.ink)
            .tint(Color.terracotta)
            .environment(\.colorScheme, .light)
            .listRowBackground(Color.paper)
    }

    func gameScreen() -> some View { modifier(GameScreen()) }
}

/// Navigation and tab bars, styled once at launch.
@MainActor
enum GameChrome {
    static func apply() {
        let night = UIColor(Color.nightTop)
        let cream = UIColor(Color.onSky)
        let gold = UIColor(Color.sunrise)
        let line = UIColor(Color.hud).withAlphaComponent(0.35)

        let bar = UINavigationBarAppearance()
        bar.configureWithOpaqueBackground()
        bar.backgroundColor = night
        bar.shadowColor = line
        bar.titleTextAttributes = [.foregroundColor: cream, .font: heading(18, .headline)]
        bar.largeTitleTextAttributes = [.foregroundColor: cream, .font: heading(32, .largeTitle)]
        UINavigationBar.appearance().standardAppearance = bar
        UINavigationBar.appearance().compactAppearance = bar
        UINavigationBar.appearance().scrollEdgeAppearance = bar
        UINavigationBar.appearance().tintColor = gold

        let tabs = UITabBarAppearance()
        tabs.configureWithOpaqueBackground()
        tabs.backgroundColor = night
        tabs.shadowColor = line
        let idle = cream.withAlphaComponent(0.7)
        for item in [tabs.stackedLayoutAppearance, tabs.inlineLayoutAppearance, tabs.compactInlineLayoutAppearance] {
            item.normal.iconColor = idle
            item.normal.titleTextAttributes = [.foregroundColor: idle]
            item.selected.iconColor = gold
            item.selected.titleTextAttributes = [.foregroundColor: gold]
        }
        UITabBar.appearance().standardAppearance = tabs
        UITabBar.appearance().scrollEdgeAppearance = tabs
    }

    private static func heading(_ size: CGFloat, _ style: UIFont.TextStyle) -> UIFont {
        let font = UIFont(name: "Sniglet-Regular", size: size) ?? UIFont.systemFont(ofSize: size, weight: .bold)
        return UIFontMetrics(forTextStyle: style).scaledFont(for: font)
    }
}
