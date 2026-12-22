import SwiftUI

struct QuizView: View {
    let pool: [SoundItem]
    @EnvironmentObject private var player: AudioPlayer

    @State private var answer: SoundItem?
    @State private var options: [SoundItem] = []
    @State private var picked: SoundItem?
    @State private var score = 0
    @State private var rounds = 0

    private var canPlay: Bool { Set(pool.map(\.name)).count >= 4 }

    var body: some View {
        VStack(spacing: 20) {
            if !canPlay {
                ContentUnavailableView(
                    "Not enough sounds yet",
                    systemImage: "questionmark.bubble",
                    description: Text("The game needs at least four different sounds.")
                )
            } else if let answer {
                Text("Score \(score) / \(rounds)")
                    .font(.system(.title3, design: .rounded, weight: .bold))

                Button {
                    player.play(answer)
                } label: {
                    ZStack {
                        Circle().fill(.pink.gradient)
                        Image(systemName: "speaker.wave.3.fill")
                            .font(.system(size: 54)).foregroundStyle(.white)
                    }
                    .frame(width: 150, height: 150)
                }
                .accessibilityLabel("Play the mystery sound")

                VStack(spacing: 10) {
                    ForEach(options) { option in
                        Button { choose(option) } label: {
                            Text(option.name)
                                .frame(maxWidth: .infinity).padding()
                                .background(background(for: option), in: RoundedRectangle(cornerRadius: 16))
                                .foregroundStyle(.primary)
                        }
                        .disabled(picked != nil)
                    }
                }

                if picked != nil {
                    Button("Next sound") { next() }.buttonStyle(.borderedProminent)
                }
            }
            Spacer()
        }
        .padding()
        .navigationTitle("Guess the sound")
        .onAppear { if canPlay && answer == nil { next() } }
        .onDisappear { player.stop() }
        .sensoryFeedback(.success, trigger: picked?.id == answer?.id && picked != nil)
    }

    private func background(for option: SoundItem) -> Color {
        guard let picked else { return Color(.secondarySystemGroupedBackground) }
        if option.name == answer?.name { return .green.opacity(0.4) }
        if option.id == picked.id { return .red.opacity(0.35) }
        return Color(.secondarySystemGroupedBackground)
    }

    private func choose(_ option: SoundItem) {
        picked = option
        rounds += 1
        if option.name == answer?.name { score += 1 }
    }

    private func next() {
        picked = nil
        // One sound per distinct name so options never repeat.
        var seen = Set<String>()
        let unique = pool.shuffled().filter { seen.insert($0.name).inserted }
        guard unique.count >= 4 else { return }
        let four = Array(unique.prefix(4))
        options = four
        answer = four.randomElement()
        if let answer { player.play(answer) }
    }
}
