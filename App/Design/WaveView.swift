import SwiftUI

/// Layered, slowly moving sine waves. Freezes when Reduce Motion is on.
struct WaveView: View {
    var colors: [Color]
    var amplitude: CGFloat = 12
    var speed: Double = 1

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            let t = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate * speed
            Canvas { context, size in
                for layer in 0..<3 {
                    let phase = t * (1.0 + Double(layer) * 0.4) + Double(layer) * 1.7
                    let amp = amplitude * (1 - CGFloat(layer) * 0.25)
                    let freq = 1.5 + Double(layer) * 0.5
                    var path = Path()
                    path.move(to: CGPoint(x: 0, y: size.height))
                    var x: CGFloat = 0
                    while x <= size.width {
                        let angle = Double(x / size.width) * .pi * 2 * freq + phase
                        let y = size.height * 0.5 + CGFloat(sin(angle)) * amp
                        path.addLine(to: CGPoint(x: x, y: y))
                        x += 4
                    }
                    path.addLine(to: CGPoint(x: size.width, y: size.height))
                    path.closeSubpath()
                    let color = colors[layer % max(colors.count, 1)]
                    context.fill(path, with: .color(color.opacity(0.35 + 0.2 * Double(layer))))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

#Preview {
    WaveView(colors: [.cyan, .blue, .indigo], amplitude: 18)
        .frame(height: 120)
}
