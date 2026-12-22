import SwiftUI

/// A small layered scene for each habitat. Fills whatever frame it is given.
/// Drifts very gently, and holds still when Reduce Motion is on.
struct HabitatArt: View {
    var category: SoundCategory

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(category: SoundCategory) {
        self.category = category
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20.0, paused: reduceMotion)) { timeline in
            let time = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                HabitatPainter(context: context, size: size, time: time).paint(category)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Positions are fractions of the frame (0...1). Sizes are fractions of `u`, the shorter side.
private struct HabitatPainter {
    let context: GraphicsContext
    let size: CGSize
    let time: Double

    private var w: CGFloat { size.width }
    private var h: CGFloat { size.height }
    private var u: CGFloat { min(size.width, size.height) }

    func paint(_ category: SoundCategory) {
        switch category {
        case .birds: meadow()
        case .mammals: forest()
        case .animals: barnyard()
        case .insects: garden()
        case .arachnids: cobwebNook()
        case .frogs: pond()
        case .ocean: shore()
        case .fantasy: dreamland()
        }
    }

    // MARK: - Helpers

    private func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * w, y: y * h) }

    private func wave(_ speed: Double, _ offset: Double = 0) -> CGFloat {
        CGFloat(sin(time * speed + offset))
    }

    private func fill(_ path: Path, _ hex: UInt32, _ opacity: Double = 1) {
        context.fill(path, with: .color(Color(hex: hex).opacity(opacity)))
    }

    private func line(_ path: Path, _ hex: UInt32, width: CGFloat, opacity: Double = 1) {
        context.stroke(path, with: .color(Color(hex: hex).opacity(opacity)),
                       style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    private func oval(_ center: CGPoint, _ rx: CGFloat, _ ry: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: center.x - rx, y: center.y - ry, width: rx * 2, height: ry * 2))
    }

    private func dot(_ center: CGPoint, _ radius: CGFloat, _ hex: UInt32, _ opacity: Double = 1) {
        fill(oval(center, radius, radius), hex, opacity)
    }

    private func sky(_ top: UInt32, _ bottom: UInt32) {
        context.fill(Path(CGRect(origin: .zero, size: size)),
                     with: .linearGradient(Gradient(colors: [Color(hex: top), Color(hex: bottom)]),
                                           startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
    }

    private func glow(_ center: CGPoint, _ radius: CGFloat, _ hex: UInt32) {
        dot(center, radius * 1.8, hex, 0.18)
        dot(center, radius * 1.35, hex, 0.28)
        dot(center, radius, hex)
    }

    /// A rolling band of land: heights at left, middle and right, filled to the bottom.
    private func hill(_ left: CGFloat, _ mid: CGFloat, _ right: CGFloat, _ hex: UInt32) {
        var path = Path()
        path.move(to: pt(0, left))
        path.addCurve(to: pt(0.5, mid), control1: pt(0.17, left - 0.07), control2: pt(0.33, mid - 0.02))
        path.addCurve(to: pt(1, right), control1: pt(0.67, mid + 0.02), control2: pt(0.83, right - 0.08))
        path.addLine(to: pt(1, 1))
        path.addLine(to: pt(0, 1))
        path.closeSubpath()
        fill(path, hex)
    }

    private func cloud(_ center: CGPoint, _ s: CGFloat, _ opacity: Double) {
        var path = Path()
        path.addEllipse(in: CGRect(x: center.x - s, y: center.y - s * 0.35, width: s, height: s * 0.7))
        path.addEllipse(in: CGRect(x: center.x - s * 0.5, y: center.y - s * 0.7, width: s, height: s))
        path.addEllipse(in: CGRect(x: center.x, y: center.y - s * 0.4, width: s, height: s * 0.75))
        fill(path, 0xFFFDF7, opacity)
    }

    private func flower(_ center: CGPoint, _ r: CGFloat, _ petal: UInt32) {
        for index in 0..<5 {
            let a = CGFloat(index) / 5 * 2 * .pi
            dot(CGPoint(x: center.x + cos(a) * r, y: center.y + sin(a) * r), r * 0.8, petal)
        }
        dot(center, r * 0.65, 0xFFD966)
    }

    private func star(_ center: CGPoint, _ r: CGFloat, _ hex: UInt32, _ opacity: Double) {
        var path = Path()
        path.move(to: CGPoint(x: center.x, y: center.y - r))
        path.addQuadCurve(to: CGPoint(x: center.x + r, y: center.y), control: center)
        path.addQuadCurve(to: CGPoint(x: center.x, y: center.y + r), control: center)
        path.addQuadCurve(to: CGPoint(x: center.x - r, y: center.y), control: center)
        path.addQuadCurve(to: CGPoint(x: center.x, y: center.y - r), control: center)
        fill(path, hex, opacity)
    }

    private func leaf(from base: CGPoint, to tip: CGPoint, width: CGFloat, _ hex: UInt32) {
        let dx = tip.x - base.x, dy = tip.y - base.y
        let length = max((dx * dx + dy * dy).squareRoot(), 1)
        let nx = -dy / length * width, ny = dx / length * width
        let mid = CGPoint(x: (base.x + tip.x) / 2, y: (base.y + tip.y) / 2)
        var path = Path()
        path.move(to: base)
        path.addQuadCurve(to: tip, control: CGPoint(x: mid.x + nx, y: mid.y + ny))
        path.addQuadCurve(to: base, control: CGPoint(x: mid.x - nx, y: mid.y - ny))
        fill(path, hex)
        var vein = Path()
        vein.move(to: base)
        vein.addLine(to: mid)
        line(vein, 0xFFF6E5, width: u * 0.008, opacity: 0.4)
    }

    private func crescent(_ center: CGPoint, _ r: CGFloat) {
        dot(center, r * 1.6, 0xFFF1C9, 0.15)
        var path = Path()
        path.move(to: CGPoint(x: center.x, y: center.y - r))
        path.addCurve(to: CGPoint(x: center.x, y: center.y + r),
                      control1: CGPoint(x: center.x - r * 1.35, y: center.y - r),
                      control2: CGPoint(x: center.x - r * 1.35, y: center.y + r))
        path.addCurve(to: CGPoint(x: center.x, y: center.y - r),
                      control1: CGPoint(x: center.x - r * 0.45, y: center.y + r * 0.5),
                      control2: CGPoint(x: center.x - r * 0.45, y: center.y - r * 0.5))
        fill(path, 0xFFF1C9)
    }

    // MARK: - Meadow (birds)

    private func meadow() {
        sky(0x7EC8E3, 0xFFF0CF)
        glow(pt(0.80, 0.22), u * 0.11, 0xFFD166)
        cloud(pt(0.22 + 0.03 * wave(0.15), 0.20), u * 0.14, 0.95)
        cloud(pt(0.56 + 0.04 * wave(0.11, 2), 0.34), u * 0.09, 0.8)

        // A little flock of far-off birds.
        for (index, spot) in [pt(0.42, 0.18), pt(0.52, 0.13), pt(0.61, 0.21)].enumerated() {
            let s = u * 0.04
            let flap = wave(2.2, Double(index)) * s * 0.35
            var path = Path()
            path.move(to: CGPoint(x: spot.x - s, y: spot.y - flap))
            path.addQuadCurve(to: spot, control: CGPoint(x: spot.x - s * 0.5, y: spot.y - s * 0.7))
            path.addQuadCurve(to: CGPoint(x: spot.x + s, y: spot.y - flap),
                              control: CGPoint(x: spot.x + s * 0.5, y: spot.y - s * 0.7))
            line(path, 0x3F5F8F, width: u * 0.013)
        }

        hill(0.62, 0.52, 0.66, 0xB5D98A)
        hill(0.68, 0.74, 0.60, 0x8CC477)

        // A round tree on the right-hand hill.
        var trunk = Path()
        trunk.move(to: pt(0.82, 0.70))
        trunk.addLine(to: pt(0.82, 0.54))
        line(trunk, 0x8A5A3B, width: u * 0.035)
        dot(pt(0.82, 0.49), u * 0.11, 0x4F9466)
        dot(CGPoint(x: w * 0.82 - u * 0.08, y: h * 0.54), u * 0.075, 0x5AA56F)
        dot(CGPoint(x: w * 0.82 + u * 0.08, y: h * 0.53), u * 0.08, 0x6BAA75)

        hill(0.82, 0.78, 0.86, 0x6BAA75)
        let blooms: [(CGFloat, CGFloat, UInt32)] = [
            (0.08, 0.89, 0xFF8A7A), (0.20, 0.94, 0xFFFDF7), (0.33, 0.86, 0xFFB347),
            (0.50, 0.92, 0xFFFDF7), (0.66, 0.87, 0xFF9FB2), (0.90, 0.93, 0xFF8A7A),
        ]
        for (index, bloom) in blooms.enumerated() {
            let x = w * bloom.0 + wave(1.1, Double(index)) * u * 0.008
            flower(CGPoint(x: x, y: h * bloom.1), u * 0.022, bloom.2)
        }
    }

    // MARK: - Forest (mammals)

    private func pine(_ x: CGFloat, base: CGFloat, height: CGFloat, _ hex: UInt32) {
        let cx = x * w, by = base * h, th = height * u
        var trunk = Path()
        trunk.move(to: CGPoint(x: cx, y: by))
        trunk.addLine(to: CGPoint(x: cx, y: by - th * 0.25))
        line(trunk, 0x5B3826, width: th * 0.09)
        for tier in 0..<3 {
            let t = CGFloat(tier)
            let bottom = by - th * (0.14 + t * 0.24)
            let top = bottom - th * 0.45
            let half = th * (0.34 - t * 0.07)
            var path = Path()
            path.move(to: CGPoint(x: cx, y: top))
            path.addQuadCurve(to: CGPoint(x: cx + half, y: bottom),
                              control: CGPoint(x: cx + half * 0.3, y: bottom - th * 0.14))
            path.addQuadCurve(to: CGPoint(x: cx - half, y: bottom),
                              control: CGPoint(x: cx, y: bottom + th * 0.07))
            path.addQuadCurve(to: CGPoint(x: cx, y: top),
                              control: CGPoint(x: cx - half * 0.3, y: bottom - th * 0.14))
            fill(path, hex)
        }
    }

    private func forest() {
        sky(0x8E5A78, 0xFFC08A)
        glow(pt(0.24, 0.24), u * 0.10, 0xFFE8B8)
        hill(0.58, 0.50, 0.56, 0xC9785A)
        for (index, x) in [0.06, 0.20, 0.38, 0.55, 0.70, 0.86, 0.98].enumerated() {
            pine(CGFloat(x), base: 0.70, height: index.isMultiple(of: 2) ? 0.32 : 0.25, 0x9A5A45)
        }
        hill(0.68, 0.73, 0.66, 0x7C4A32)
        pine(0.10, base: 0.86, height: 0.55, 0x3F6B52)
        pine(0.26, base: 0.82, height: 0.36, 0x4E7F5C)
        pine(0.76, base: 0.83, height: 0.40, 0x4E7F5C)
        pine(0.92, base: 0.89, height: 0.60, 0x35604A)
        hill(0.84, 0.82, 0.88, 0x4A2F28)
        // Toadstools.
        for (x, y, s) in [(0.40, 0.93, 0.045), (0.47, 0.95, 0.03), (0.66, 0.91, 0.035)] {
            let c = pt(CGFloat(x), CGFloat(y))
            let r = u * CGFloat(s)
            fill(Path(roundedRect: CGRect(x: c.x - r * 0.3, y: c.y - r * 0.2, width: r * 0.6, height: r),
                      cornerRadius: r * 0.3), 0xFFF1DC)
            var cap = Path()
            cap.move(to: CGPoint(x: c.x - r, y: c.y))
            cap.addCurve(to: CGPoint(x: c.x + r, y: c.y),
                         control1: CGPoint(x: c.x - r, y: c.y - r * 1.3),
                         control2: CGPoint(x: c.x + r, y: c.y - r * 1.3))
            cap.closeSubpath()
            fill(cap, 0xFF8A7A)
            dot(CGPoint(x: c.x - r * 0.3, y: c.y - r * 0.5), r * 0.16, 0xFFF6E5)
        }
        for index in 0..<7 {
            let i = Double(index)
            let x = w * CGFloat(0.12 + i * 0.125) + wave(0.6, i * 2.1) * u * 0.03
            let y = h * CGFloat(0.55 + 0.12 * sin(i * 1.9)) + wave(0.8, i) * u * 0.03
            let glowing = 0.6 + 0.4 * Double(wave(1.6, i * 1.3))
            dot(CGPoint(x: x, y: y), u * 0.022, 0xFFE27A, 0.25 * glowing)
            dot(CGPoint(x: x, y: y), u * 0.008, 0xFFF3B0, glowing)
        }
    }

    // MARK: - Barnyard (animals)

    private func barnyard() {
        sky(0xFFB86B, 0xFFEBC2)
        glow(pt(0.18, 0.40), u * 0.13, 0xFFF0B0)
        cloud(pt(0.45 + 0.03 * wave(0.13), 0.18), u * 0.11, 0.85)
        cloud(pt(0.86 + 0.02 * wave(0.17, 1), 0.28), u * 0.08, 0.7)
        hill(0.60, 0.56, 0.62, 0xF2C35B)
        hill(0.72, 0.66, 0.70, 0xC9B24F)

        // Barn.
        let bw = u * 0.36, bh = u * 0.24
        let bx = w * 0.68 - bw / 2, by = h * 0.74
        var barn = Path()
        barn.move(to: CGPoint(x: bx, y: by))
        barn.addLine(to: CGPoint(x: bx, y: by - bh))
        barn.addLine(to: CGPoint(x: bx + bw * 0.2, y: by - bh * 1.45))
        barn.addLine(to: CGPoint(x: bx + bw * 0.5, y: by - bh * 1.7))
        barn.addLine(to: CGPoint(x: bx + bw * 0.8, y: by - bh * 1.45))
        barn.addLine(to: CGPoint(x: bx + bw, y: by - bh))
        barn.addLine(to: CGPoint(x: bx + bw, y: by))
        barn.closeSubpath()
        fill(barn, 0xD9593D)
        var roof = Path()
        roof.move(to: CGPoint(x: bx - bw * 0.04, y: by - bh * 0.98))
        roof.addLine(to: CGPoint(x: bx + bw * 0.2, y: by - bh * 1.47))
        roof.addLine(to: CGPoint(x: bx + bw * 0.5, y: by - bh * 1.72))
        roof.addLine(to: CGPoint(x: bx + bw * 0.8, y: by - bh * 1.47))
        roof.addLine(to: CGPoint(x: bx + bw * 1.04, y: by - bh * 0.98))
        line(roof, 0xFFF6E5, width: u * 0.025)
        let door = CGRect(x: bx + bw * 0.34, y: by - bh * 0.72, width: bw * 0.32, height: bh * 0.72)
        fill(Path(door), 0x8E3B2C)
        var cross = Path()
        cross.addRect(door)
        cross.move(to: CGPoint(x: door.minX, y: door.minY))
        cross.addLine(to: CGPoint(x: door.maxX, y: door.maxY))
        cross.move(to: CGPoint(x: door.maxX, y: door.minY))
        cross.addLine(to: CGPoint(x: door.minX, y: door.maxY))
        line(cross, 0xFFF6E5, width: u * 0.01)
        dot(CGPoint(x: bx + bw * 0.5, y: by - bh * 1.18), bw * 0.08, 0xFFD966)

        hill(0.80, 0.78, 0.82, 0x9DB65A)

        // Hay bale.
        let bale = pt(0.20, 0.84)
        dot(bale, u * 0.10, 0xF0B440)
        for ring in [0.07, 0.045, 0.022] {
            line(oval(bale, u * CGFloat(ring), u * CGFloat(ring)), 0xB9802A, width: u * 0.008)
        }

        // Fence.
        var rails = Path()
        rails.move(to: pt(0.34, 0.875))
        rails.addLine(to: pt(1.02, 0.875))
        rails.move(to: pt(0.34, 0.925))
        rails.addLine(to: pt(1.02, 0.925))
        line(rails, 0xFFF3DC, width: u * 0.018)
        var x: CGFloat = 0.38
        while x < 1 {
            var post = Path()
            post.move(to: pt(x, 0.97))
            post.addLine(to: pt(x, 0.84))
            line(post, 0xFFF3DC, width: u * 0.028)
            x += 0.11
        }
    }

    // MARK: - Garden (insects)

    private func garden() {
        sky(0xD8F0B8, 0x8CC477)
        for (x, y, r) in [(0.18, 0.22, 0.14), (0.72, 0.16, 0.10), (0.52, 0.46, 0.18), (0.92, 0.50, 0.12)] {
            dot(pt(CGFloat(x), CGFloat(y)), u * CGFloat(r), 0xFFFDF7, 0.22)
        }
        hill(0.74, 0.66, 0.72, 0x6BAA75)

        let sway = wave(0.8) * u * 0.02
        leaf(from: pt(-0.02, 0.95), to: CGPoint(x: w * 0.04 + u * 0.22 + sway, y: h * 0.40), width: u * 0.22, 0x3F8262)
        leaf(from: pt(1.02, 0.96), to: CGPoint(x: w * 0.96 - u * 0.20 - sway, y: h * 0.34), width: u * 0.24, 0x4F9466)
        leaf(from: pt(0.02, 1.0), to: CGPoint(x: w * 0.02 + u * 0.38, y: h * 0.72), width: u * 0.18, 0x5AA56F)

        let flowers: [(CGFloat, CGFloat, UInt32)] = [
            (0.30, 0.54, 0xFF8A7A), (0.66, 0.42, 0xFFFDF7), (0.79, 0.66, 0xC77DC9),
        ]
        for (index, f) in flowers.enumerated() {
            let head = CGPoint(x: w * f.0 + wave(0.9, Double(index) * 2) * u * 0.02, y: h * f.1)
            var stem = Path()
            stem.move(to: pt(f.0, 1))
            stem.addQuadCurve(to: head, control: CGPoint(x: w * f.0 - u * 0.05, y: h * (f.1 + 1) / 2))
            line(stem, 0x3F8262, width: u * 0.018)
            flower(head, u * 0.05, f.2)
        }

        // A round little beetle and a drifting butterfly.
        let bug = pt(0.50, 0.84)
        leaf(from: pt(0.36, 0.89), to: pt(0.66, 0.84), width: u * 0.14, 0xA8CF6A)
        dot(CGPoint(x: bug.x + u * 0.055, y: bug.y - u * 0.02), u * 0.032, 0x4A3028)
        dot(bug, u * 0.055, 0xF0645A)
        dot(CGPoint(x: bug.x - u * 0.02, y: bug.y - u * 0.015), u * 0.012, 0x4A3028)
        dot(CGPoint(x: bug.x + u * 0.012, y: bug.y + u * 0.018), u * 0.010, 0x4A3028)

        let fly = CGPoint(x: w * 0.46 + wave(0.5) * u * 0.08, y: h * 0.24 + wave(1.0) * u * 0.04)
        let flap = 0.75 + 0.25 * wave(5)
        for side in [CGFloat(-1), 1] {
            fill(oval(CGPoint(x: fly.x + side * u * 0.042 * flap, y: fly.y - u * 0.018), u * 0.042 * flap, u * 0.045), 0xFFB347)
            fill(oval(CGPoint(x: fly.x + side * u * 0.032 * flap, y: fly.y + u * 0.032), u * 0.030 * flap, u * 0.028), 0xFF8A7A)
        }
        fill(oval(fly, u * 0.010, u * 0.05), 0x4A3028)

        var x: CGFloat = 0
        var index = 0
        while x <= 1.02 {
            let height: CGFloat = index.isMultiple(of: 3) ? 0.16 : 0.10
            leaf(from: pt(x, 1.02), to: CGPoint(x: x * w + wave(1.2, Double(index)) * u * 0.012, y: h - u * height),
                 width: u * 0.035, index.isMultiple(of: 2) ? 0x3F8262 : 0x5AA56F)
            x += 0.045
            index += 1
        }
    }

    // MARK: - Cobweb Nook (arachnids)

    private func web(at corner: CGPoint, radius: CGFloat, from start: CGFloat, to end: CGFloat) {
        let spokes = 6
        func point(_ index: Int, _ r: CGFloat) -> CGPoint {
            let a = start + (end - start) * CGFloat(index) / CGFloat(spokes - 1)
            return CGPoint(x: corner.x + cos(a) * r, y: corner.y + sin(a) * r)
        }
        var path = Path()
        for index in 0..<spokes {
            path.move(to: corner)
            path.addLine(to: point(index, radius))
        }
        for ring in 1...4 {
            let r = radius * CGFloat(ring) * 0.22
            path.move(to: point(0, r))
            for index in 1..<spokes {
                let a = start + (end - start) * (CGFloat(index) - 0.5) / CGFloat(spokes - 1)
                let sag = CGPoint(x: corner.x + cos(a) * r * 0.84, y: corner.y + sin(a) * r * 0.84)
                path.addQuadCurve(to: point(index, r), control: sag)
            }
        }
        line(path, 0xF4ECFF, width: max(u * 0.006, 0.8), opacity: 0.6)
    }

    private func cobwebNook() {
        sky(0x3B2F5C, 0x8B74B8)
        for index in 0..<14 {
            let i = Double(index)
            let x = CGFloat((i * 0.618).truncatingRemainder(dividingBy: 1))
            let y = CGFloat((i * 0.377 + 0.07).truncatingRemainder(dividingBy: 0.6))
            star(pt(x, y), u * 0.014, 0xFFF1C9, 0.55 + 0.4 * Double(wave(1.1, i)))
        }
        crescent(pt(0.62, 0.20), u * 0.09)
        web(at: pt(0, 0), radius: u * 0.62, from: 0, to: .pi / 2)
        web(at: pt(1, 0), radius: u * 0.45, from: .pi / 2, to: .pi)

        // A friendly spider swaying on a thread.
        let body = CGPoint(x: w * 0.76 + wave(0.9) * u * 0.02, y: h * 0.46 + wave(0.6) * u * 0.025)
        var thread = Path()
        thread.move(to: pt(0.76, 0))
        thread.addLine(to: body)
        line(thread, 0xF4ECFF, width: max(u * 0.006, 0.8), opacity: 0.8)
        let r = u * 0.075
        var legs = Path()
        for side in [CGFloat(-1), 1] {
            for index in 0..<4 {
                let dy = (CGFloat(index) - 1.5) * r * 0.45
                legs.move(to: CGPoint(x: body.x + side * r * 0.7, y: body.y + dy * 0.5))
                legs.addQuadCurve(to: CGPoint(x: body.x + side * r * 1.85, y: body.y + dy * 1.6 + r * 0.35),
                                  control: CGPoint(x: body.x + side * r * 1.5, y: body.y + dy * 1.6 - r * 0.55))
            }
        }
        line(legs, 0x2A2042, width: r * 0.17)
        dot(body, r, 0x2A2042)
        for side in [CGFloat(-1), 1] {
            let eye = CGPoint(x: body.x + side * r * 0.36, y: body.y + r * 0.05)
            dot(eye, r * 0.27, 0xFFFDF7)
            dot(CGPoint(x: eye.x, y: eye.y + r * 0.05), r * 0.15, 0x2A2042)
            dot(CGPoint(x: body.x + side * r * 0.6, y: body.y + r * 0.42), r * 0.13, 0xFF8A7A, 0.8)
        }

        hill(0.82, 0.76, 0.84, 0x4E3E78)
        hill(0.90, 0.88, 0.89, 0x2F254A)
        for (x, y) in [(0.14, 0.86), (0.22, 0.90), (0.62, 0.85)] {
            let c = pt(CGFloat(x), CGFloat(y))
            dot(c, u * 0.045, 0xC9B6F2, 0.25)
            fill(oval(c, u * 0.028, u * 0.018), 0xC9B6F2)
            var stalk = Path()
            stalk.move(to: c)
            stalk.addLine(to: CGPoint(x: c.x, y: c.y + u * 0.04))
            line(stalk, 0xC9B6F2, width: u * 0.012)
        }
    }

    // MARK: - Pond (frogs)

    private func cattail(_ x: CGFloat, top: CGFloat, phase: Double) {
        let tip = CGPoint(x: x * w + wave(0.9, phase) * u * 0.018, y: top * h)
        var stem = Path()
        stem.move(to: pt(x, 1))
        stem.addQuadCurve(to: tip, control: CGPoint(x: x * w, y: h * (top + 1) / 2))
        line(stem, 0x2F6B4F, width: u * 0.015)
        fill(Path(roundedRect: CGRect(x: tip.x - u * 0.022, y: tip.y + u * 0.03, width: u * 0.044, height: u * 0.13),
                  cornerRadius: u * 0.022), 0x8A5A3B)
    }

    private func lilyPad(_ center: CGPoint, _ r: CGFloat) {
        var pad = context
        pad.translateBy(x: center.x, y: center.y + wave(1.0, Double(center.x)) * u * 0.006)
        pad.scaleBy(x: 1, y: 0.42)
        var path = Path()
        path.move(to: .zero)
        path.addArc(center: .zero, radius: r, startAngle: .degrees(-60), endAngle: .degrees(-100), clockwise: false)
        path.closeSubpath()
        pad.fill(path, with: .color(Color(hex: 0x6BAA75)))
        pad.stroke(path, with: .color(Color(hex: 0x3F8262)), lineWidth: r * 0.08)
    }

    private func pond() {
        sky(0xBDEBD6, 0xF3F7D0)
        glow(pt(0.70, 0.20), u * 0.09, 0xFFE9A8)
        hill(0.46, 0.38, 0.44, 0x7FD1AE)
        hill(0.50, 0.53, 0.46, 0x4BAE93)

        var water = Path()
        water.addRect(CGRect(x: 0, y: h * 0.58, width: w, height: h * 0.42))
        context.fill(water, with: .linearGradient(
            Gradient(colors: [Color(hex: 0x6FCBC0), Color(hex: 0x2F7D74)]),
            startPoint: CGPoint(x: 0, y: h * 0.58), endPoint: CGPoint(x: 0, y: h)))

        for (index, spot) in [(0.30, 0.66), (0.70, 0.90), (0.62, 0.64)].enumerated() {
            let grow = CGFloat((time * 0.25 + Double(index) * 0.33).truncatingRemainder(dividingBy: 1))
            let r = u * (0.04 + 0.11 * grow)
            line(oval(pt(CGFloat(spot.0), CGFloat(spot.1)), r, r * 0.3), 0xFFFDF7,
                 width: u * 0.007, opacity: Double(1 - grow) * 0.7)
        }

        lilyPad(pt(0.30, 0.80), u * 0.17)
        lilyPad(pt(0.66, 0.74), u * 0.13)
        lilyPad(pt(0.56, 0.93), u * 0.10)

        // A pink water lily.
        let bloom = pt(0.66, 0.73)
        for dx in [CGFloat(-1), 1, -0.5, 0.5, 0] {
            leaf(from: bloom, to: CGPoint(x: bloom.x + dx * u * 0.075, y: bloom.y - u * (0.09 - abs(dx) * 0.05)),
                 width: u * 0.045, dx == 0 ? 0xFFC2CF : 0xFF9FB2)
        }

        cattail(0.06, top: 0.36, phase: 0)
        cattail(0.13, top: 0.48, phase: 1.3)
        cattail(0.90, top: 0.30, phase: 2.2)
        cattail(0.96, top: 0.46, phase: 3.1)
        for (x, lean) in [(0.03, 0.06), (0.10, -0.04), (0.17, 0.05), (0.85, -0.06), (0.93, 0.03)] {
            leaf(from: pt(CGFloat(x), 1.02), to: pt(CGFloat(x + lean), 0.64), width: u * 0.05, 0x3F8262)
        }
    }

    // MARK: - Shore (ocean)

    private func swell(_ level: CGFloat, height: CGFloat, speed: Double, phase: Double, _ hex: UInt32) {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: h))
        for step in 0...40 {
            let f = CGFloat(step) / 40
            let y = h * level + CGFloat(sin(Double(f) * .pi * 5 + time * speed + phase)) * u * height
            path.addLine(to: CGPoint(x: f * w, y: y))
        }
        path.addLine(to: CGPoint(x: w, y: h))
        path.closeSubpath()
        fill(path, hex)
    }

    private func shore() {
        sky(0x9ADCE6, 0xFFE3BF)
        glow(pt(0.72, 0.36), u * 0.12, 0xFFD166)
        cloud(pt(0.24 + 0.03 * wave(0.12), 0.20), u * 0.12, 0.9)
        swell(0.50, height: 0.012, speed: 0.5, phase: 0, 0x63C5C9)

        // Sailboat.
        let boat = CGPoint(x: w * 0.30 + wave(0.2) * u * 0.05, y: h * 0.52 + wave(1.0) * u * 0.008)
        let s = u * 0.11
        var sail = Path()
        sail.move(to: CGPoint(x: boat.x, y: boat.y - s * 1.6))
        sail.addQuadCurve(to: CGPoint(x: boat.x + s * 0.85, y: boat.y - s * 0.25),
                          control: CGPoint(x: boat.x + s * 0.75, y: boat.y - s))
        sail.addLine(to: CGPoint(x: boat.x, y: boat.y - s * 0.25))
        sail.closeSubpath()
        fill(sail, 0xFFFDF7)
        var jib = Path()
        jib.move(to: CGPoint(x: boat.x - s * 0.08, y: boat.y - s * 1.3))
        jib.addLine(to: CGPoint(x: boat.x - s * 0.65, y: boat.y - s * 0.25))
        jib.addLine(to: CGPoint(x: boat.x - s * 0.08, y: boat.y - s * 0.25))
        jib.closeSubpath()
        fill(jib, 0xFF8A7A)
        var hull = Path()
        hull.move(to: CGPoint(x: boat.x - s, y: boat.y - s * 0.12))
        hull.addLine(to: CGPoint(x: boat.x + s, y: boat.y - s * 0.12))
        hull.addQuadCurve(to: CGPoint(x: boat.x - s, y: boat.y - s * 0.12),
                          control: CGPoint(x: boat.x, y: boat.y + s * 0.9))
        fill(hull, 0x8A5A3B)

        swell(0.58, height: 0.018, speed: 0.8, phase: 2, 0x3596A8)

        // A whale tail waving hello.
        let tail = CGPoint(x: w * 0.74, y: h * 0.66 + wave(0.7) * u * 0.02)
        var fluke = Path()
        fluke.move(to: CGPoint(x: tail.x - u * 0.025, y: tail.y + u * 0.08))
        fluke.addQuadCurve(to: CGPoint(x: tail.x - u * 0.02, y: tail.y - u * 0.07),
                           control: CGPoint(x: tail.x, y: tail.y))
        fluke.addQuadCurve(to: CGPoint(x: tail.x - u * 0.14, y: tail.y - u * 0.13),
                           control: CGPoint(x: tail.x - u * 0.13, y: tail.y - u * 0.06))
        fluke.addQuadCurve(to: CGPoint(x: tail.x, y: tail.y - u * 0.09),
                           control: CGPoint(x: tail.x - u * 0.05, y: tail.y - u * 0.16))
        fluke.addQuadCurve(to: CGPoint(x: tail.x + u * 0.14, y: tail.y - u * 0.13),
                           control: CGPoint(x: tail.x + u * 0.05, y: tail.y - u * 0.16))
        fluke.addQuadCurve(to: CGPoint(x: tail.x + u * 0.02, y: tail.y - u * 0.07),
                           control: CGPoint(x: tail.x + u * 0.13, y: tail.y - u * 0.06))
        fluke.addQuadCurve(to: CGPoint(x: tail.x + u * 0.03, y: tail.y + u * 0.08),
                           control: CGPoint(x: tail.x, y: tail.y))
        fluke.closeSubpath()
        fill(fluke, 0x24607F)

        swell(0.69, height: 0.022, speed: 1.1, phase: 4, 0x2C7F99)
        swell(0.78, height: 0.016, speed: 1.3, phase: 1, 0xFFF6E5)
        hill(0.82, 0.80, 0.86, 0xF3CF91)

        // Starfish and a shell.
        let c = pt(0.20, 0.91)
        var fish = Path()
        for index in 0..<10 {
            let a = CGFloat(index) / 10 * 2 * .pi - .pi / 2 + 0.25
            let r = u * (index.isMultiple(of: 2) ? 0.065 : 0.028)
            let p = CGPoint(x: c.x + cos(a) * r, y: c.y + sin(a) * r)
            if index == 0 { fish.move(to: p) } else { fish.addLine(to: p) }
        }
        fish.closeSubpath()
        fill(fish, 0xFF8A7A)
        line(fish, 0xFF8A7A, width: u * 0.018)
        let shell = pt(0.76, 0.93)
        for index in 0..<5 {
            let a = CGFloat.pi * (1.15 + CGFloat(index) * 0.175)
            var rib = Path()
            rib.move(to: shell)
            rib.addLine(to: CGPoint(x: shell.x + cos(a) * u * 0.055, y: shell.y + sin(a) * u * 0.055))
            line(rib, 0xFFF6E5, width: u * 0.022)
        }
        dot(shell, u * 0.016, 0xE8A987)
    }

    // MARK: - Dreamland (fantasy)

    private func island(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat, phase: Double) {
        let c = CGPoint(x: x * w, y: y * h + wave(0.7, phase) * u * 0.022)
        let r = s * u
        var rock = Path()
        rock.move(to: CGPoint(x: c.x - r, y: c.y))
        rock.addQuadCurve(to: CGPoint(x: c.x - r * 0.15, y: c.y + r * 0.95),
                          control: CGPoint(x: c.x - r * 0.7, y: c.y + r * 0.3))
        rock.addQuadCurve(to: CGPoint(x: c.x + r, y: c.y),
                          control: CGPoint(x: c.x + r * 0.55, y: c.y + r * 0.55))
        rock.closeSubpath()
        fill(rock, 0x7A5BB0)
        fill(oval(c, r * 1.06, r * 0.24), 0x8FD6A8)
        var trunk = Path()
        trunk.move(to: CGPoint(x: c.x + r * 0.25, y: c.y))
        trunk.addQuadCurve(to: CGPoint(x: c.x + r * 0.32, y: c.y - r * 0.6),
                           control: CGPoint(x: c.x + r * 0.15, y: c.y - r * 0.3))
        line(trunk, 0x8A5A3B, width: r * 0.12)
        dot(CGPoint(x: c.x + r * 0.32, y: c.y - r * 0.75), r * 0.34, 0xFF9FB2)
        dot(CGPoint(x: c.x + r * 0.08, y: c.y - r * 0.58), r * 0.22, 0xFFC2CF)
        dot(CGPoint(x: c.x + r * 0.56, y: c.y - r * 0.56), r * 0.22, 0xFF9FB2)
        flower(CGPoint(x: c.x - r * 0.45, y: c.y - r * 0.08), r * 0.07, 0xFFFDF7)
    }

    private func dreamland() {
        sky(0x4C3A82, 0xFFB7C5)
        for index in 0..<18 {
            let i = Double(index)
            let x = CGFloat((i * 0.618 + 0.05).truncatingRemainder(dividingBy: 1))
            let y = CGFloat((i * 0.293 + 0.04).truncatingRemainder(dividingBy: 0.55))
            star(pt(x, y), u * (index.isMultiple(of: 4) ? 0.030 : 0.014), 0xFFF1C9,
                 0.6 + 0.4 * Double(wave(1.4, i * 1.7)))
        }
        crescent(pt(0.82, 0.22), u * 0.12)

        // A soft ribbon of light.
        var ribbon = Path()
        ribbon.move(to: pt(-0.05, 0.55))
        ribbon.addCurve(to: pt(1.05, 0.42),
                        control1: CGPoint(x: w * 0.3, y: h * 0.25 + wave(0.4) * u * 0.05),
                        control2: CGPoint(x: w * 0.65, y: h * 0.72 - wave(0.4) * u * 0.05))
        line(ribbon, 0x8EE3D0, width: u * 0.07, opacity: 0.22)
        line(ribbon, 0xFFF1C9, width: u * 0.018, opacity: 0.35)

        island(0.30, 0.55, 0.19, phase: 0)
        island(0.73, 0.65, 0.14, phase: 2)
        island(0.54, 0.34, 0.07, phase: 4)

        cloud(pt(0.10 + 0.02 * wave(0.2), 0.96), u * 0.24, 0.75)
        cloud(pt(0.48 + 0.02 * wave(0.16, 2), 1.00), u * 0.28, 0.9)
        cloud(pt(0.88 + 0.02 * wave(0.18, 4), 0.94), u * 0.22, 0.75)
    }
}

#Preview {
    ScrollView {
        VStack(spacing: 12) {
            ForEach(SoundCategory.allCases) { category in
                HabitatArt(category: category)
                    .frame(height: 180)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            }
        }
        .padding()
    }
}
