import SwiftUI

// Micro-interactions shared by every screen. The rules are in
// .claude/skills/micro-interactions/SKILL.md: springs that can be interrupted, a haptic for anything
// that changes, and a calm version for Reduce Motion.

extension Animation {
    /// Quick and slightly bouncy: presses, toggles, small things.
    static let tap = Animation.spring(response: 0.28, dampingFraction: 0.62)
    /// Softer: cards growing, lists reordering, things sliding past.
    static let move = Animation.spring(response: 0.42, dampingFraction: 0.82)
}

// MARK: - Button press

/// Every button sinks into its shadow while held and springs back.
struct GameButtonStyle: ButtonStyle {
    /// Nil for buttons that make their own sound.
    var sound: UISound? = .tap
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed
        configuration.label
            .scaleEffect(down && !reduceMotion ? 0.95 : 1)
            .offset(y: down && !reduceMotion ? 2 : 0)
            .brightness(down ? -0.05 : 0)
            .animation(.tap, value: down)
            .onChange(of: down) { _, pressed in
                if pressed { sound?.play() }
            }
            .sensoryFeedback(trigger: down) { _, pressed in
                pressed ? .impact(weight: .light, intensity: 0.7) : nil
            }
    }
}

extension ButtonStyle where Self == GameButtonStyle {
    static var game: GameButtonStyle { GameButtonStyle() }
    /// Presses in without the tap sound.
    static var quietGame: GameButtonStyle { GameButtonStyle(sound: nil) }
}

// MARK: - Magnetic buttons

/// The big round buttons lean towards the finger and snap back when it lets go.
private struct Magnetic: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState(resetTransaction: Transaction(animation: .tap)) private var pull = CGSize.zero

    func body(content: Content) -> some View {
        content
            .offset(pull)
            .simultaneousGesture(
                DragGesture(minimumDistance: 4)
                    .updating($pull) { value, state, _ in
                        guard !reduceMotion else { return }
                        state = CGSize(width: max(-12, min(12, value.translation.width * 0.3)),
                                       height: max(-12, min(12, value.translation.height * 0.3)))
                    }
            )
    }
}

// MARK: - Finger spotlight

/// A soft light follows a sideways drag, or flashes where a card is tapped, and the card tips towards it.
/// Vertical drags are left to the scroll view.
private struct Spotlight: ViewModifier {
    var radius: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var spot: CGPoint?
    @State private var size = CGSize(width: 1, height: 1)

    func body(content: Content) -> some View {
        content
            .overlay {
                GeometryReader { proxy in
                    let at = spot ?? CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2)
                    RadialGradient(colors: [Color.white.opacity(0.45), .clear],
                                   center: UnitPoint(x: at.x / max(proxy.size.width, 1),
                                                     y: at.y / max(proxy.size.height, 1)),
                                   startRadius: 0, endRadius: 170)
                        .opacity(spot == nil ? 0 : 1)
                        .onAppear { size = proxy.size }
                        .onChange(of: proxy.size) { _, new in size = new }
                }
                .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            .rotation3DEffect(.degrees(tilt), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
            .simultaneousGesture(
                DragGesture(minimumDistance: 14)
                    .onChanged { value in
                        guard abs(value.translation.width) > abs(value.translation.height) else { return }
                        spot = value.location
                    }
                    .onEnded { _ in fade() }
            )
            .simultaneousGesture(
                SpatialTapGesture().onEnded { value in
                    spot = value.location
                    fade()
                }
            )
    }

    private var tilt: Double {
        guard let spot, !reduceMotion else { return 0 }
        return Double(max(-1, min(1, spot.x / max(size.width, 1) * 2 - 1))) * 7
    }

    private func fade() {
        withAnimation(.easeOut(duration: 0.6)) { spot = nil }
    }
}

// MARK: - Shake, poke, rise

/// A small "not quite" shake.
private struct Shake: GeometryEffect {
    var amount: CGFloat
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 9 * sin(amount * .pi * 6), y: 0))
    }
}

/// Tap the mascot and it wiggles.
private struct Pokeable: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pokes = 0

    func body(content: Content) -> some View {
        content
            .keyframeAnimator(initialValue: 0.0, trigger: pokes) { view, turn in
                view.rotationEffect(.degrees(reduceMotion ? 0 : turn), anchor: .bottom)
            } keyframes: { _ in
                SpringKeyframe(-9, duration: 0.12)
                SpringKeyframe(8, duration: 0.14)
                SpringKeyframe(-4, duration: 0.12)
                SpringKeyframe(0, duration: 0.2)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                pokes += 1
                UISound.tap.play()
            }
            .sensoryFeedback(.impact(weight: .medium), trigger: pokes)
    }
}

/// Cards rise into place as they scroll on screen.
private struct RiseOnScroll: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let calm = reduceMotion
        content.scrollTransition(.interactive, axis: .vertical) { view, phase in
            view
                .opacity(phase.isIdentity || calm ? 1 : 0.55)
                .scaleEffect(phase.isIdentity || calm ? 1 : 0.94)
                .offset(y: phase.isIdentity || calm ? 0 : phase.value * 14)
        }
    }
}

extension View {
    func magnetic() -> some View { modifier(Magnetic()) }
    func spotlight(radius: CGFloat = 24) -> some View { modifier(Spotlight(radius: radius)) }
    /// `count` goes up by one for every shake.
    func shake(_ count: Int) -> some View { modifier(Shake(amount: CGFloat(count))) }
    func pokeable() -> some View { modifier(Pokeable()) }
    func riseOnScroll() -> some View { modifier(RiseOnScroll()) }
}

// MARK: - Number counter

/// Counts up from zero when it appears and rolls its digits whenever the number changes.
struct CountUp: View {
    let value: Int
    var text: (Int) -> String = { "\($0)" }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = 0

    var body: some View {
        Text(verbatim: text(shown))
            .monospacedDigit()
            .contentTransition(.numericText(value: Double(shown)))
            .onAppear { roll(to: value) }
            .onChange(of: value) { _, new in roll(to: new) }
    }

    private func roll(to new: Int) {
        if reduceMotion {
            shown = new
        } else {
            withAnimation(.spring(response: 0.7, dampingFraction: 0.9)) { shown = new }
        }
    }
}

// MARK: - Animated undo

struct UndoAction: Identifiable {
    let id = UUID()
    let message: String
    let undo: () -> Void
}

/// A bar that says what was removed, with a ring running out. Tap Undo to bring it back.
private struct UndoToast: ViewModifier {
    @Binding var action: UndoAction?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var left = 1.0

    private var seconds: Double { UIAccessibility.isVoiceOverRunning ? 12 : 5 }

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .bottom) {
                if let action {
                    bar(action)
                        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.move, value: action?.id)
            .task(id: action?.id) {
                guard let current = action else { return }
                left = 1
                UISound.remove.play()
                UIAccessibility.post(notification: .announcement, argument: current.message)
                withAnimation(.linear(duration: seconds)) { left = 0 }
                try? await Task.sleep(for: .seconds(seconds))
                if !Task.isCancelled { action = nil }
            }
    }

    private func bar(_ current: UndoAction) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().stroke(Color.ink.opacity(0.15), lineWidth: 4)
                Circle()
                    .trim(from: 0, to: left)
                    .stroke(Color.terracotta, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 26, height: 26)
            .accessibilityHidden(true)
            Text(current.message)
                .font(.cozy(15, relativeTo: .subheadline))
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                current.undo()
                action = nil
                UISound.undo.play()
            } label: {
                Text(L("motion.undo"))
                    .font(.cozy(16, relativeTo: .headline).weight(.bold))
                    .padding(.horizontal, 14)
                    .frame(minHeight: 44)
                    .gameFace(in: Capsule())
            }
            .buttonStyle(.quietGame)
        }
        .padding(12)
        .paperCard(radius: 20)
        .padding(.horizontal)
        .padding(.bottom, 10)
    }
}

extension View {
    func undoToast(_ action: Binding<UndoAction?>) -> some View { modifier(UndoToast(action: action)) }
}

// MARK: - Interruptible card flip

/// One side of a turning card. A spring drives the angle, so tapping again turns it back mid-flight.
struct FlipSide: ViewModifier, Animatable {
    var angle: Double
    let isBack: Bool

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    func body(content: Content) -> some View {
        let showing = isBack ? angle > 90 : angle <= 90
        content
            .rotation3DEffect(.degrees(isBack ? angle - 180 : angle), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
            .opacity(showing ? 1 : 0)
            .allowsHitTesting(showing)
            .accessibilityHidden(!showing)
    }
}
