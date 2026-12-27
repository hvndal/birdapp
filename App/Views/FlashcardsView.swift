import SwiftUI

/// Flip cards for critters you have met: hear the voice, turn the card over, and say how it went.
struct FlashcardsView: View {
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var player: AudioPlayer
    @EnvironmentObject private var game: GameStore
    @EnvironmentObject private var purchases: PurchaseStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The cards of this round, or nil until the first one is dealt.
    @State private var session: [SoundItem]?
    @State private var index = 0
    @State private var flipped = false
    @State private var knewCount = 0
    @State private var learningCount = 0
    /// Which way the last card left: right for "knew it", left for "still learning".
    @State private var lastKnew = true

    @ScaledMetric(relativeTo: .title) private var playSize: CGFloat = 72

    private var pool: [SoundItem] {
        PlayPool.critters(library: library, game: game, purchases: purchases)
    }

    /// The card on top, or nil when there is no round or it is finished.
    private var card: SoundItem? {
        guard let session, session.indices.contains(index) else { return nil }
        return session[index]
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                content
            }
            .padding()
        }
        .nightSky()
        .safeAreaInset(edge: .bottom) {
            if card != nil {
                actionBar
            }
        }
        .navigationTitle(L("play.cards.title"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if session?.isEmpty ?? true { deal() }
            #if DEBUG
            // The store screenshot shows the answer side.
            if DemoShot.current == .cards {
                var cards = Array(DemoShot.birds(in: library).prefix(10))
                if cards.count > 1 { cards.swapAt(0, 1) }
                session = cards
                flipped = true
            }
            #endif
        }
        .onDisappear { stopSound() }
        .sensoryFeedback(.selection, trigger: flipped)
    }

    @ViewBuilder private var content: some View {
        if let card {
            Text(L("play.cards.progress", index + 1, session?.count ?? 0))
                .font(.cozy(15, relativeTo: .subheadline))
                .foregroundStyle(Color.onSky)
            flipCard(card)
            SlowSoundNote(item: card, mode: .secret, color: .onSky)
            if player.failed && player.current?.id == card.id {
                Text(L("play.cards.loadFailed"))
                    .font(.cozy(15, relativeTo: .subheadline))
                    .foregroundStyle(Color.onSky)
                    .multilineTextAlignment(.center)
            }
        } else if pool.isEmpty {
            PlayMessageCard(mood: .sleepy, title: L("play.cards.empty.title"),
                            text: L("play.cards.empty.body"))
        } else if let session {
            if session.isEmpty {
                PlayMessageCard(mood: .sleepy, title: L("play.cards.caughtUp.title"),
                                text: L("play.cards.caughtUp.body"))
            } else {
                summary
            }
        }
    }

    // MARK: - The card

    private func flipCard(_ item: SoundItem) -> some View {
        FlipCard(flipped: flipped, reduceMotion: reduceMotion, front: front(item), back: back(item))
            .contentShape(Rectangle())
            .spotlight()
            .onTapGesture { flip() }
            // A new card is a new view, so it starts face down without turning back first.
            .id(index)
            .transition(reduceMotion ? .opacity : .asymmetric(
                insertion: .scale(scale: 0.9).combined(with: .opacity),
                removal: .move(edge: lastKnew ? .trailing : .leading).combined(with: .opacity)))
    }

    private func front(_ item: SoundItem) -> some View {
        face {
            picture(item, revealed: false)
            Text(L("play.cards.mystery"))
                .font(.display(26))
            playButton(item)
            Text(L("play.cards.tapToFlip"))
                .font(.cozy(14, relativeTo: .footnote))
        }
    }

    private func back(_ item: SoundItem) -> some View {
        face {
            picture(item, revealed: true)
            Text(library.name(item))
                .font(.display(26))
                .accessibilityAddTraits(.isHeader)
            Text(item.category.habitat)
                .font(.cozy(17).weight(.bold))
            if let place = placeName(of: item) {
                Label(place, systemImage: "mappin.and.ellipse")
                    .font(.cozy(15, relativeTo: .subheadline))
            }
            playButton(item)
            if let photo = item.photo {
                Text(L("play.cards.photoCredit", photo.author, photo.license))
                    .font(.cozy(12, relativeTo: .caption))
            }
        }
    }

    private func face<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 14) {
            content()
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(Color.ink)
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 440)
        .paperCard()
    }

    /// The photo fills a fixed window without widening the card.
    private func picture(_ item: SoundItem, revealed: Bool) -> some View {
        Color.clear
            .frame(height: 170)
            .overlay {
                CritterPhoto(item: item, revealed: revealed)
                    .allowsHitTesting(false)
            }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func playButton(_ item: SoundItem) -> some View {
        let sounding: Bool = player.isPlaying && player.current?.id == item.id
        let label: String = sounding ? L("play.cards.pause") : L("play.cards.play")

        return Button { player.toggle(item, mode: .secret) } label: {
            Image(systemName: sounding ? "pause.fill" : "play.fill")
                .contentTransition(.symbolEffect(.replace))
                .font(.system(size: playSize * 0.4, weight: .bold))
                .frame(width: playSize, height: playSize)
                .gameFace(in: Circle())
        }
        .buttonStyle(.game)
        .soundRipples(item.id)
        .accessibilityLabel(label)
    }

    private func placeName(of item: SoundItem) -> String? {
        if let code = item.country { return countryName(code) }
        return item.continent?.title
    }

    // MARK: - Buttons and summary

    private var actionBar: some View {
        VStack(spacing: 0) {
            if flipped {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) {
                        learningButton
                        knewButton
                    }
                    VStack(spacing: 10) {
                        knewButton
                        learningButton
                    }
                }
            } else {
                pill(L("play.cards.flip"), symbol: "arrow.triangle.2.circlepath", fill: Color.sunrise) {
                    flip()
                }
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(Color.nightBottom)
    }

    private var knewButton: some View {
        pill(L("play.cards.knew"), symbol: "checkmark", fill: Color.moss) { answer(knew: true) }
    }

    private var learningButton: some View {
        pill(L("play.cards.learning"), symbol: "leaf.fill", fill: Color.sky) { answer(knew: false) }
    }

    private func pill(_ title: String, symbol: String, fill: Color,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.display(19, relativeTo: .headline))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, minHeight: 48)
                .gameFace(fill, in: Capsule())
        }
        .buttonStyle(.game)
    }

    private var summary: some View {
        VStack(spacing: 16) {
            PlayMessageCard(mood: .excited, title: L("play.cards.done.title"),
                            text: L("play.cards.done.knew", knewCount) + "\n"
                                + L("play.cards.done.learning", learningCount))
            pill(L("play.cards.done.again"), symbol: "arrow.clockwise", fill: Color.sunrise) {
                deal()
            }
        }
    }

    // MARK: - Game

    /// Deals due cards first, then ones not seen yet.
    private func deal() {
        session = game.deck.session(from: pool)
        index = 0
        flipped = false
        knewCount = 0
        learningCount = 0
    }

    private func flip() {
        guard let card else { return }
        let showAnswer: Bool = !flipped
        flipped = showAnswer
        UISound.flip.play()
        if showAnswer {
            UIAccessibility.post(notification: .announcement, argument: library.name(card))
        }
    }

    private func answer(knew: Bool) {
        guard let card else { return }
        stopSound()
        game.answerCard(card, knew: knew)
        if knew { knewCount += 1 } else { learningCount += 1 }
        lastKnew = knew
        withAnimation(reduceMotion ? nil : .move) {
            flipped = false
            index += 1
        }
    }

    /// Stops only this game's own sound.
    private func stopSound() {
        if let card, player.current?.id == card.id { player.stop() }
    }
}

/// Two sides of one card.
private struct FlipCard<Front: View, Back: View>: View {
    let flipped: Bool
    let reduceMotion: Bool
    let front: Front
    let back: Back

    var body: some View {
        ZStack {
            if reduceMotion {
                front.opacity(flipped ? 0 : 1).accessibilityHidden(flipped)
                back.opacity(flipped ? 1 : 0).accessibilityHidden(!flipped)
            } else {
                front.modifier(FlipSide(angle: flipped ? 180 : 0, isBack: false))
                back.modifier(FlipSide(angle: flipped ? 180 : 0, isBack: true))
            }
        }
        .animation(reduceMotion ? .easeInOut(duration: 0.25) : .spring(response: 0.5, dampingFraction: 0.75),
                   value: flipped)
    }
}
