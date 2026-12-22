import SwiftUI

/// How Pip is feeling right now.
enum PipMood: CaseIterable {
    case happy, listening, sleepy, excited
}

/// WildEar's mascot: a small round listener with two very large, soft ears.
/// Drawn on a 200 x 200 design grid and scaled to `size`.
struct PipView: View {
    var mood: PipMood = .happy
    var size: CGFloat = 120

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(mood: PipMood = .happy, size: CGFloat = 120) {
        self.mood = mood
        self.size = size
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { timeline in
            figure(at: reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate)
        }
        .frame(width: 200, height: 200)
        .scaleEffect(size / 200)
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(spokenLabel))
        .accessibilityAddTraits(.isImage)
    }

    private var spokenLabel: String {
        switch mood {
        case .happy: L("shell.pip.happy")
        case .listening: L("shell.pip.listening")
        case .sleepy: L("shell.pip.sleepy")
        case .excited: L("shell.pip.excited")
        }
    }

    // MARK: - Figure

    private func figure(at time: TimeInterval) -> some View {
        let period: Double = mood == .sleepy ? 5.2 : (mood == .excited ? 1.6 : 3.4)
        let breath = CGFloat(sin(time * 2 * .pi / period))
        let lift: CGFloat = mood == .excited ? -abs(breath) * 5 : 0
        let sway = Double(breath) * (mood == .sleepy ? 1.5 : 2.5)

        return ZStack {
            Ellipse()
                .fill(Color.black.opacity(0.10))
                .frame(width: 116, height: 16)
                .offset(y: 89)

            ZStack {
                ear(side: -1, sway: sway)
                ear(side: 1, sway: sway)
                tuft
                torso
                face
                paws
            }
            .scaleEffect(x: 1 - breath * 0.008, y: 1 + breath * 0.018, anchor: .bottom)
            .rotationEffect(.degrees(mood == .listening ? 5 : 0), anchor: .bottom)
            .offset(y: lift)

            extras(breath: breath)
        }
        .frame(width: 200, height: 200)
    }

    /// `side` is -1 for the left ear and 1 for the right.
    private func ear(side: CGFloat, sway: Double) -> some View {
        let angle: Double
        let length: CGFloat
        switch mood {
        case .happy: angle = 34; length = 94
        case .listening: angle = side > 0 ? 18 : 40; length = side > 0 ? 100 : 94
        case .sleepy: angle = 70; length = 78
        case .excited: angle = 24; length = 98
        }
        return ZStack {
            PipEarShape()
                .fill(LinearGradient(colors: [Color(hex: 0xF7A661), Color(hex: 0xE57F4A)],
                                     startPoint: .top, endPoint: .bottom))
            PipEarShape()
                .fill(LinearGradient(colors: [Color(hex: 0xFFC7B0), Color(hex: 0xFF8A7A)],
                                     startPoint: .top, endPoint: .bottom))
                .frame(width: 38, height: length * 0.70)
                .offset(y: -3)
        }
        .frame(width: 64, height: length)
        .rotationEffect(.degrees(Double(side) * (angle + sway)), anchor: .bottom)
        .offset(x: side * 28, y: -8 - length / 2)
    }

    private var tuft: some View {
        PipTuftShape()
            .stroke(Color(hex: 0xE57F4A), style: StrokeStyle(lineWidth: 6, lineCap: .round))
            .frame(width: 22, height: 20)
            .offset(x: 2, y: -34)
    }

    private var torso: some View {
        ZStack {
            PipBodyShape()
                .fill(LinearGradient(colors: [Color(hex: 0xFFCB8C), Color(hex: 0xF6A060)],
                                     startPoint: .top, endPoint: .bottom))
                .frame(width: 136, height: 114)
                .offset(y: 29)
            Ellipse()
                .fill(Color(hex: 0xFFF1D8))
                .frame(width: 74, height: 36)
                .offset(y: 66)
            Ellipse()
                .fill(Color.white.opacity(0.25))
                .frame(width: 42, height: 18)
                .rotationEffect(.degrees(-24))
                .offset(x: -30, y: -10)
        }
    }

    private var paws: some View {
        ZStack {
            ForEach([-1, 1], id: \.self) { side in
                Ellipse()
                    .fill(Color(hex: 0xFFE0B5))
                    .frame(width: 30, height: 18)
                    .offset(x: CGFloat(side) * 27, y: 82)
            }
        }
    }

    // MARK: - Face

    private var face: some View {
        let ink = Color(hex: 0x4A3028)
        let line = StrokeStyle(lineWidth: 4.5, lineCap: .round, lineJoin: .round)
        return ZStack {
            ForEach([-1, 1], id: \.self) { side in
                Ellipse()
                    .fill(Color(hex: 0xFF7F6E).opacity(0.45))
                    .frame(width: 22, height: 13)
                    .offset(x: CGFloat(side) * 42, y: 33)
                eye(ink: ink, line: line)
                    .offset(x: CGFloat(side) * 25, y: 17)
            }
            Ellipse()
                .fill(ink)
                .frame(width: 11, height: 7.5)
                .offset(y: 28)
            mouth(ink: ink, line: line)
                .offset(y: 39)
        }
    }

    @ViewBuilder
    private func eye(ink: Color, line: StrokeStyle) -> some View {
        switch mood {
        case .happy, .listening:
            let tall: CGFloat = mood == .listening ? 20 : 18
            ZStack {
                Ellipse().fill(ink).frame(width: 14, height: tall)
                Circle().fill(Color.white).frame(width: 5.5, height: 5.5).offset(x: 2.5, y: -4)
                Circle().fill(Color.white.opacity(0.7)).frame(width: 2.5, height: 2.5).offset(x: -2.5, y: 4)
            }
        case .sleepy:
            PipArcShape(upward: false).stroke(ink, style: line).frame(width: 17, height: 7)
        case .excited:
            PipArcShape(upward: true).stroke(ink, style: line).frame(width: 18, height: 10)
        }
    }

    @ViewBuilder
    private func mouth(ink: Color, line: StrokeStyle) -> some View {
        switch mood {
        case .happy:
            PipArcShape(upward: false).stroke(ink, style: line).frame(width: 18, height: 7)
        case .listening:
            Ellipse().fill(ink).frame(width: 9, height: 10).offset(y: 1)
        case .sleepy:
            PipArcShape(upward: false).stroke(ink, style: line).frame(width: 9, height: 3)
        case .excited:
            ZStack {
                PipOpenMouthShape().fill(ink)
                Ellipse().fill(Color(hex: 0xFF8A7A)).frame(width: 12, height: 6).offset(y: 3.5)
            }
            .frame(width: 24, height: 16)
            .offset(y: 3)
        }
    }

    // MARK: - Little extras around Pip

    @ViewBuilder
    private func extras(breath: CGFloat) -> some View {
        switch mood {
        case .happy:
            EmptyView()
        case .listening:
            ZStack {
                ForEach(0..<2, id: \.self) { index in
                    PipSoundArcShape()
                        .stroke(Color(hex: 0x5AA9D6).opacity(0.9 - 0.35 * Double(index)),
                                style: StrokeStyle(lineWidth: 4, lineCap: .round))
                        .frame(width: 9, height: 24 + CGFloat(index) * 14)
                        .offset(x: 81 + CGFloat(index) * 11 + breath * 2, y: 6)
                }
            }
        case .sleepy:
            ZStack {
                PipZShape()
                    .stroke(Color(hex: 0x9C88C9), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
                    .frame(width: 15, height: 15)
                    .offset(x: 46, y: -52 - breath * 3)
                PipZShape()
                    .stroke(Color(hex: 0x9C88C9), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                    .frame(width: 10, height: 10)
                    .offset(x: 30, y: -36 - breath * 2)
            }
        case .excited:
            ZStack {
                sparkle(14).offset(x: -82, y: 2)
                sparkle(18).offset(x: 84, y: -10)
                sparkle(12).offset(x: 2, y: -76)
            }
            .scaleEffect(1 + breath * 0.04)
        }
    }

    private func sparkle(_ side: CGFloat) -> some View {
        PipSparkleShape().fill(Color(hex: 0xFFB347)).frame(width: side, height: side)
    }
}

// MARK: - Shapes

/// Narrow at the root, wide and round at the top.
private struct PipEarShape: Shape {
    func path(in rect: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height)
        }
        var path = Path()
        path.move(to: p(0.5, 1))
        path.addCurve(to: p(0, 0.36), control1: p(0.18, 0.96), control2: p(0, 0.66))
        path.addCurve(to: p(0.5, 0), control1: p(0, 0.13), control2: p(0.22, 0))
        path.addCurve(to: p(1, 0.36), control1: p(0.78, 0), control2: p(1, 0.13))
        path.addCurve(to: p(0.5, 1), control1: p(1, 0.66), control2: p(0.82, 0.96))
        path.closeSubpath()
        return path
    }
}

/// A soft blob, a little wider at the bottom than the top.
private struct PipBodyShape: Shape {
    func path(in rect: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height)
        }
        var path = Path()
        path.move(to: p(0.5, 0))
        path.addCurve(to: p(1, 0.60), control1: p(0.82, 0), control2: p(1, 0.27))
        path.addCurve(to: p(0.5, 1), control1: p(1, 0.90), control2: p(0.80, 1))
        path.addCurve(to: p(0, 0.60), control1: p(0.20, 1), control2: p(0, 0.90))
        path.addCurve(to: p(0.5, 0), control1: p(0, 0.27), control2: p(0.18, 0))
        path.closeSubpath()
        return path
    }
}

private struct PipTuftShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX - rect.width * 0.2, y: rect.maxY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.3),
                          control: CGPoint(x: rect.minX + rect.width * 0.2, y: rect.minY - rect.height * 0.2))
        return path
    }
}

private struct PipArcShape: Shape {
    var upward: Bool
    func path(in rect: CGRect) -> Path {
        let endY = upward ? rect.maxY : rect.minY
        let controlY = upward ? rect.minY - rect.height : rect.maxY + rect.height
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: endY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: endY),
                          control: CGPoint(x: rect.midX, y: controlY))
        return path
    }
}

private struct PipOpenMouthShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addCurve(to: CGPoint(x: rect.minX, y: rect.minY),
                      control1: CGPoint(x: rect.maxX - rect.width * 0.08, y: rect.maxY + rect.height * 0.3),
                      control2: CGPoint(x: rect.minX + rect.width * 0.08, y: rect.maxY + rect.height * 0.3))
        path.closeSubpath()
        return path
    }
}

private struct PipSoundArcShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY),
                          control: CGPoint(x: rect.maxX + rect.width, y: rect.midY))
        return path
    }
}

private struct PipZShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        return path
    }
}

private struct PipSparkleShape: Shape {
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.midY), control: c)
        path.addQuadCurve(to: CGPoint(x: rect.midX, y: rect.maxY), control: c)
        path.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.midY), control: c)
        path.addQuadCurve(to: CGPoint(x: rect.midX, y: rect.minY), control: c)
        path.closeSubpath()
        return path
    }
}

#Preview {
    VStack(spacing: 16) {
        ForEach(PipMood.allCases, id: \.self) { PipView(mood: $0, size: 160) }
    }
    .padding()
    .background(Color.cream)
}
