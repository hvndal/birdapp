import SwiftUI

/// A round progress track. `value` runs from 0 to 1.
/// The full circle is a thin guide, dark enough to see on cream and paper (about 3:1), and the
/// progress is a thicker arc on top, so the two differ in width and not only in colour.
struct ProgressRing: View {
    var value: Double
    var color: Color
    var lineWidth: CGFloat = 6

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var clamped: Double { min(max(value, 0), 1) }
    private var trackWidth: CGFloat { max(lineWidth * 0.35, 1.5) }
    private var percent: Int { Int((clamped * 100).rounded()) }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.ink.opacity(0.55), lineWidth: trackWidth)
            Circle()
                .trim(from: 0, to: CGFloat(clamped))
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .opacity(clamped > 0 ? 1 : 0)
        }
        .padding(lineWidth / 2)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.6), value: clamped)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("shell.ring.label"))
        .accessibilityValue(L("shell.ring.value", percent))
    }
}

#Preview {
    ProgressRing(value: 0.4, color: .orange)
        .frame(width: 80, height: 80)
}
