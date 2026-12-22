import SwiftUI

/// "Who's that?" game. Pip listens along and is kind about every answer.
struct QuizView: View {
    let pool: [SoundItem]

    @EnvironmentObject private var player: AudioPlayer
    @EnvironmentObject private var soundBook: SoundBookStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var round: QuizRound?
    @State private var picked: SoundItem?
    @State private var guessed = 0
    @State private var played = 0
    /// The app's "finished listening" handler, set aside while the answer is secret.
    @State private var heldHandler: ((SoundItem) -> Void)?

    @ScaledMetric(relativeTo: .title) private var playSize: CGFloat = 96

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                if !Quiz.canPlay(pool) {
                    ContentUnavailableView {
                        Label("Not enough sounds yet", systemImage: "waveform")
                    } description: {
                        Text("The game needs at least four different sounds.")
                    }
                } else if let round {
                    header(for: round)
                    playButton(for: round)
                    VStack(spacing: 12) {
                        ForEach(round.options) { option in
                            optionButton(option, in: round)
                        }
                    }
                    if picked != nil {
                        Button { nextRound() } label: {
                            Text("Next sound")
                                .font(.display(20))
                                .frame(maxWidth: .infinity)
                                .padding()
                                .foregroundStyle(Color.plum)
                                .background(Color.sunrise, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding()
        }
        .background(Color.cream.ignoresSafeArea())
        .navigationTitle("Guess the sound")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { if round == nil { nextRound() } }
        .onDisappear {
            player.stop()
            restoreCollecting()
        }
        .sensoryFeedback(.success, trigger: guessed)
    }

    // MARK: - Pieces

    private func header(for round: QuizRound) -> some View {
        VStack(spacing: 8) {
            PipView(mood: mood(for: round), size: 110)
            Text(message(for: round))
                .font(.display(22))
                .foregroundStyle(Color.ink)
                .multilineTextAlignment(.center)
            if played > 0 {
                Text("\(guessed) of \(played) guessed")
                    .font(.cozy(15, relativeTo: .subheadline))
                    .foregroundStyle(Color.ink)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func playButton(for round: QuizRound) -> some View {
        VStack(spacing: 8) {
            Button { play(round.answer) } label: {
                Image(systemName: "speaker.wave.3.fill")
                    .font(.system(size: playSize * 0.4))
                    .foregroundStyle(Color.plum)
                    .frame(width: playSize, height: playSize)
                    .background(Color.sky, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(picked == nil ? "Play the mystery sound" : "Play \(round.answer.name) again")

            if isSounding(round.answer) {
                WaveView(colors: [.sky, .moss, .plum], amplitude: 8)
                    .frame(height: 36)
            }
            if player.failed {
                Text("That sound couldn't load. Check your connection, or try again in a moment.")
                    .font(.cozy(15, relativeTo: .subheadline))
                    .foregroundStyle(Color.ink)
                    .multilineTextAlignment(.center)
                if picked == nil {
                    Button("Try a different sound") { nextRound() }
                        .font(.cozy())
                }
            }
        }
    }

    private func optionButton(_ option: SoundItem, in round: QuizRound) -> some View {
        let revealed = picked != nil
        let isAnswer = revealed && round.isCorrect(option)
        let isMiss = revealed && !isAnswer && picked?.id == option.id

        return Button { choose(option, in: round) } label: {
            HStack(spacing: 10) {
                Text(option.name)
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
            .frame(maxWidth: .infinity)
            .paperCard(radius: 18)
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(isAnswer ? Color.moss : (isMiss ? Color.peach : .clear), lineWidth: 3)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(option.name)
        .accessibilityValue(isAnswer ? "Correct answer" : (isMiss ? "Your guess" : ""))
    }

    private func mood(for round: QuizRound) -> PipMood {
        guard let picked else { return isSounding(round.answer) ? .listening : .happy }
        return round.isCorrect(picked) ? .excited : .happy
    }

    private func message(for round: QuizRound) -> String {
        guard let picked else { return "Who could that be?" }
        if round.isCorrect(picked) { return "You know that voice! It's \(round.answer.name)." }
        return "Good try! That one was \(round.answer.name)."
    }

    // MARK: - Game

    private func isSounding(_ item: SoundItem) -> Bool {
        player.isPlaying && player.current?.id == item.id
    }

    private func choose(_ option: SoundItem, in round: QuizRound) {
        guard picked == nil else { return }
        player.stop()
        restoreCollecting()
        played += 1
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
            picked = option
        }
        if round.isCorrect(option) {
            guessed += 1
            soundBook.guessedRight(round.answer)
        }
        UIAccessibility.post(notification: .announcement, argument: message(for: round))
    }

    private func nextRound() {
        player.stop()
        // Prefer critters already in the Sound Book, if there are enough of them.
        let collected = pool.filter { soundBook.book.record(for: $0.id) != nil }
        let source = Quiz.canPlay(collected) ? collected : pool
        guard let new = Quiz.makeRound(from: source, avoiding: round?.answer) else { return }
        picked = nil
        round = new
        play(new.answer)
    }

    /// Before an answer, a full listen must not collect (the celebration would give it away).
    private func play(_ item: SoundItem) {
        if picked == nil { holdCollecting() } else { restoreCollecting() }
        player.play(item)
    }

    private func holdCollecting() {
        guard let handler = player.onFinished else { return }
        heldHandler = handler
        player.onFinished = nil
    }

    private func restoreCollecting() {
        guard let handler = heldHandler else { return }
        player.onFinished = handler
        heldHandler = nil
    }
}
