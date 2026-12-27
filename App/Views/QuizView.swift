import SwiftUI

/// "Guess who" game. It only asks about critters you have already met, and Pip is kind about every answer.
struct QuizView: View {
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var player: AudioPlayer
    @EnvironmentObject private var game: GameStore
    @EnvironmentObject private var purchases: PurchaseStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var round: QuizRound?
    @State private var picked: SoundItem?
    /// Ids of the wrong answers Pip's Hint took away this round.
    @State private var removed: Set<String> = []
    @State private var guessed = 0
    @State private var played = 0
    @State private var showPaywall = false
    @State private var misses = 0
    /// Counts rounds, so that each new one can slide in from the side.
    @State private var number = 0

    @ScaledMetric(relativeTo: .title) private var playSize: CGFloat = 96

    private var pool: [SoundItem] {
        PlayPool.critters(library: library, game: game, purchases: purchases)
    }

    /// How many more different critters must be met before a round can be made.
    private var missing: Int {
        let names: Set<String> = Set(pool.map(\.name))
        return max(Quiz.optionCount - names.count, 0)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                if let round {
                    VStack(spacing: 18) {
                        header(for: round)
                        playButton(for: round)
                        options(for: round)
                        if picked == nil {
                            hintButton(for: round)
                        }
                    }
                    .id(number)
                    .transition(reduceMotion ? .opacity : .asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .move(edge: .leading).combined(with: .opacity)))
                } else if missing > 0 {
                    PlayMessageCard(mood: .sleepy, title: L("play.quiz.empty.title"),
                                    text: L("play.quiz.empty.body", missing))
                }
            }
            .padding()
        }
        .nightSky()
        .safeAreaInset(edge: .bottom) {
            if picked != nil {
                nextButton
            }
        }
        .navigationTitle(L("play.quiz.title"))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showPaywall) { PaywallView() }
        .onAppear { if round == nil { nextRound() } }
        .onDisappear { stopSound() }
        .sensoryFeedback(.success, trigger: guessed)
    }

    // MARK: - Pieces

    private func header(for round: QuizRound) -> some View {
        VStack(spacing: 8) {
            PipView(mood: mood(for: round), size: 110)
            Text(message(for: round, picked: picked))
                .font(.display(22))
                .foregroundStyle(Color.onSky)
                .multilineTextAlignment(.center)
            if played > 0 {
                CountUp(value: guessed) { L("play.quiz.score", $0, played) }
                    .font(.cozy(15, relativeTo: .subheadline))
                    .foregroundStyle(Color.onSky)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func playButton(for round: QuizRound) -> some View {
        let failed: Bool = player.failed && player.current?.id == round.answer.id
        let label: String = picked == nil
            ? L("play.quiz.playMystery")
            : L("play.quiz.playAgain", library.name(round.answer))

        return VStack(spacing: 8) {
            Button { play(round.answer) } label: {
                Image(systemName: "speaker.wave.3.fill")
                    .font(.system(size: playSize * 0.4))
                    .foregroundStyle(Color.plum)
                    .frame(width: playSize, height: playSize)
                    .gameFace(Color.sky, in: Circle())
                    .symbolEffect(.variableColor.iterative, isActive: isSounding(round.answer) && !reduceMotion)
            }
            .buttonStyle(.game)
            .soundRipples(round.answer.id)
            .magnetic()
            .accessibilityLabel(label)

            SlowSoundNote(item: round.answer, mode: .secret, color: .onSky)

            if isSounding(round.answer) {
                WaveView(colors: [.sky, .moss, .peach], amplitude: 8)
                    .frame(height: 36)
            }
            if failed {
                Text(L("play.quiz.loadFailed"))
                    .font(.cozy(15, relativeTo: .subheadline))
                    .foregroundStyle(Color.onSky)
                    .multilineTextAlignment(.center)
                if picked == nil {
                    Button { nextRound() } label: {
                        Text(L("play.quiz.tryAnother"))
                            .font(.cozy().weight(.bold))
                            .frame(minWidth: 44, minHeight: 44)
                    }
                }
            }
        }
    }

    private func options(for round: QuizRound) -> some View {
        let shown: [SoundItem] = round.options.filter { !removed.contains($0.id) }
        return VStack(spacing: 12) {
            ForEach(shown) { option in
                optionButton(option, in: round)
            }
        }
    }

    private func optionButton(_ option: SoundItem, in round: QuizRound) -> some View {
        let revealed: Bool = picked != nil
        let isAnswer: Bool = revealed && round.isCorrect(option)
        let isMiss: Bool = revealed && !isAnswer && picked?.id == option.id
        let border: Color = isAnswer ? Color.moss : (isMiss ? Color.peach : Color.clear)
        let value: String = isAnswer ? L("play.quiz.correct") : (isMiss ? L("play.quiz.yourGuess") : "")
        let name: String = library.name(option)

        return Button { choose(option, in: round) } label: {
            HStack(spacing: 10) {
                Text(name)
                    .font(.cozy(18))
                    .foregroundStyle(Color.ink)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if isAnswer {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.moss)
                } else if isMiss {
                    Image(systemName: "heart.fill").foregroundStyle(Color.peach)
                }
            }
            .padding()
            .frame(maxWidth: .infinity, minHeight: 44)
            .paperCard(radius: 18)
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(border, lineWidth: 3)
            }
        }
        .buttonStyle(.game)
        .shake(isMiss && !reduceMotion ? misses : 0)
        .scaleEffect(isAnswer && !reduceMotion ? 1.04 : 1)
        .animation(.tap, value: isAnswer)
        .accessibilityLabel(name)
        .accessibilityValue(value)
    }

    private func hintButton(for round: QuizRound) -> some View {
        let used: Bool = !removed.isEmpty
        let title: String = game.wallet.hints > 0
            ? L("play.quiz.hint", game.wallet.hints)
            : L("play.quiz.getHints")

        return Button { useHint(for: round) } label: {
            Label(title, systemImage: "lightbulb.fill")
                .font(.cozy(16).weight(.bold))
                .foregroundStyle(Color.ink)
                .padding(.horizontal, 18)
                .padding(.vertical, 8)
                .frame(minHeight: 44)
                .paperCard(radius: 22)
        }
        .buttonStyle(.game)
        .disabled(used)
        .opacity(used ? 0.5 : 1)
        .accessibilityHint(L("play.quiz.hintExplained"))
    }

    private var nextButton: some View {
        Button { nextRound() } label: {
            Text(L("play.quiz.next"))
                .font(.display(20))
                .frame(maxWidth: .infinity, minHeight: 44)
                .padding(.vertical, 6)
                .gameFace(in: Capsule())
        }
        .buttonStyle(.game)
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(Color.nightBottom)
    }

    private func mood(for round: QuizRound) -> PipMood {
        guard let picked else { return isSounding(round.answer) ? .listening : .happy }
        return round.isCorrect(picked) ? .excited : .happy
    }

    private func message(for round: QuizRound, picked: SoundItem?) -> String {
        guard let picked else { return L("play.quiz.who") }
        let name: String = library.name(round.answer)
        return round.isCorrect(picked) ? L("play.quiz.right", name) : L("play.quiz.wrong", name)
    }

    // MARK: - Game

    private func isSounding(_ item: SoundItem) -> Bool {
        player.isPlaying && player.current?.id == item.id
    }

    /// Before the answer a full listen must not count, so the player is told to keep it secret.
    private func play(_ item: SoundItem) {
        let mode: ListenMode = picked == nil ? .secret : .collect
        player.play(item, mode: mode)
    }

    /// Stops only this game's own sound.
    private func stopSound() {
        if let answer = round?.answer, player.current?.id == answer.id { player.stop() }
    }

    private func choose(_ option: SoundItem, in round: QuizRound) {
        guard picked == nil else { return }
        player.stop()
        played += 1
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
            picked = option
        }
        if round.isCorrect(option) {
            guessed += 1
            UISound.right.play()
            game.guessedRight(round.answer)
        } else {
            UISound.wrong.play()
            withAnimation(.linear(duration: 0.4)) { misses += 1 }
        }
        announce(message(for: round, picked: option))
    }

    /// Takes two wrong answers away for one hint, or offers more hints when there are none.
    private func useHint(for round: QuizRound) {
        guard picked == nil, removed.isEmpty else { return }
        guard game.useHint() else {
            player.pause()
            showPaywall = true
            return
        }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
            removed = Quiz.hintRemovals(for: round)
        }
        announce(L("play.quiz.hintUsed"))
    }

    private func nextRound() {
        guard let new = Quiz.makeRound(from: pool, avoiding: round?.answer) else {
            stopSound()
            round = nil
            picked = nil
            return
        }
        player.stop()
        withAnimation(reduceMotion ? nil : .move) {
            picked = nil
            removed = []
            round = new
            number += 1
        }
        player.play(new.answer, mode: .secret)
    }

    private func announce(_ text: String) {
        UIAccessibility.post(notification: .announcement, argument: text)
    }
}
