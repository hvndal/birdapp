import SwiftUI

// What the app shows while it waits on the network: photos, recordings, prices and the globe.
// Nothing for the first 200 ms, then a shape like the thing that is coming.

/// Becomes true once a wait is long enough to be worth showing.
private struct After: ViewModifier {
    let delay: Duration
    let action: () -> Void

    func body(content: Content) -> some View {
        content.task {
            try? await Task.sleep(for: delay)
            if !Task.isCancelled { action() }
        }
    }
}

extension View {
    fileprivate func after(_ delay: Duration, perform action: @escaping () -> Void) -> some View {
        modifier(After(delay: delay, action: action))
    }
}

/// A soft light sweeping across a placeholder. Fill the placeholder's frame with it and clip to its shape.
struct Shimmer: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isShowing = false
    @State private var gaveUp = false

    var body: some View {
        TimelineView(.animation(paused: reduceMotion || !isShowing || gaveUp)) { timeline in
            let turn = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.7) / 1.7
            let x = reduceMotion ? 0.5 : turn * 2 - 0.5
            LinearGradient(colors: [.clear, .white.opacity(0.4), .clear],
                           startPoint: UnitPoint(x: x - 0.5, y: 0.3),
                           endPoint: UnitPoint(x: x + 0.5, y: 0.7))
        }
        .opacity(isShowing && !gaveUp ? 1 : 0)
        .after(.milliseconds(200)) { isShowing = true }
        // A sweep that never ends promises something that is not coming.
        .after(.seconds(10)) { gaveUp = true }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Bouncing level bars: a button that is busy doing what it was pressed for.
struct SoundBars: View {
    var color = Color.plum
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate * 7
            HStack(spacing: 4) {
                ForEach(0..<5, id: \.self) { bar in
                    Capsule()
                        .fill(color)
                        .frame(width: 4, height: reduceMotion ? 10 : 8 + 14 * abs(sin(t + Double(bar) * 0.8)))
                }
            }
        }
        .frame(height: 22)
        .accessibilityLabel(L("loading.busy"))
    }
}

/// Rings spreading from a play button while its recording is on the way.
private struct SoundRipples: ViewModifier {
    let itemID: String?
    @EnvironmentObject private var player: AudioPlayer

    private var isWaiting: Bool { player.isLoading && itemID != nil && player.current?.id == itemID }

    func body(content: Content) -> some View {
        content.background {
            if isWaiting { Ripples() }
        }
    }

    private struct Ripples: View {
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @State private var isShowing = false

        var body: some View {
            TimelineView(.animation(paused: reduceMotion || !isShowing)) { timeline in
                let turn = timeline.date.timeIntervalSinceReferenceDate / 1.6
                ZStack {
                    ForEach(0..<2, id: \.self) { ring in
                        let out = reduceMotion ? 0.3 : (turn + Double(ring) * 0.5).truncatingRemainder(dividingBy: 1)
                        Circle()
                            .stroke(Color.sunrise, lineWidth: 3)
                            .scaleEffect(1 + out * 0.45)
                            .opacity(1 - out)
                    }
                }
            }
            .opacity(isShowing ? 1 : 0)
            .after(.milliseconds(200)) { isShowing = true }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

extension View {
    func soundRipples(_ itemID: String?) -> some View { modifier(SoundRipples(itemID: itemID)) }
}

/// Says what a slow recording is doing after 3 seconds, and offers another go after 10.
struct SlowSoundNote: View {
    let item: SoundItem
    var mode: ListenMode = .collect
    var color = Color.ink
    @EnvironmentObject private var player: AudioPlayer

    var body: some View {
        if player.isLoading && player.current?.id == item.id {
            Note(color: color) { player.play(item, mode: mode) }
                .id(item.id)
        }
    }

    private struct Note: View {
        let color: Color
        let retry: () -> Void
        @State private var stage = 0

        var body: some View {
            VStack(spacing: 4) {
                if stage > 0 {
                    Text(L(stage > 1 ? "loading.sound.slow" : "loading.sound"))
                        .font(.cozy(14, relativeTo: .footnote))
                        .multilineTextAlignment(.center)
                        .transition(.opacity)
                }
                if stage > 1 {
                    Button {
                        stage = 0
                        retry()
                    } label: {
                        Text(L("loading.retry"))
                            .font(.cozy(15, relativeTo: .subheadline).weight(.bold))
                            .underline()
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(.game)
                }
            }
            .foregroundStyle(color)
            .frame(minHeight: 1)
            .animation(.easeIn(duration: 0.3), value: stage)
            // Starts again after a retry, which resets the stage.
            .task(id: stage == 0) {
                try? await Task.sleep(for: .seconds(3))
                if Task.isCancelled { return }
                stage = 1
            }
            .task {
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(10))
                    if !Task.isCancelled && stage == 1 { stage = 2 }
                }
            }
        }
    }
}

/// A planet-shaped placeholder while the globe draws itself.
struct GlobeSkeleton: View {
    @State private var isShowing = false

    var body: some View {
        ZStack {
            Circle().fill(Color.sky.opacity(0.18))
            Circle().strokeBorder(Color.sky.opacity(0.45), lineWidth: 2)
            Ellipse().stroke(Color.sky.opacity(0.25), lineWidth: 1.5).scaleEffect(x: 0.45)
            Ellipse().stroke(Color.sky.opacity(0.25), lineWidth: 1.5).scaleEffect(y: 0.35)
            Shimmer().clipShape(Circle())
        }
        .aspectRatio(1, contentMode: .fit)
        .padding(40)
        .opacity(isShowing ? 1 : 0)
        .after(.milliseconds(200)) { isShowing = true }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
