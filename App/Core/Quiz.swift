import Foundation

struct QuizRound: Equatable, Sendable {
    let answer: SoundItem
    let options: [SoundItem]

    func isCorrect(_ option: SoundItem) -> Bool { option.name == answer.name }
}

/// The pool passed in should be critters the player has already met, so no names are spoiled.
enum Quiz {
    static let optionCount = 4

    static func canPlay(_ pool: [SoundItem]) -> Bool {
        Set(pool.map(\.name)).count >= optionCount
    }

    /// Four distinct names. Avoids repeating the previous answer's name.
    static func makeRound<G: RandomNumberGenerator>(
        from pool: [SoundItem], avoiding previous: SoundItem? = nil, using generator: inout G
    ) -> QuizRound? {
        var seen = Set<String>()
        let unique = pool.shuffled(using: &generator).filter { seen.insert($0.name).inserted }
        guard unique.count >= optionCount else { return nil }
        guard let answer = unique.first(where: { $0.name != previous?.name }) else { return nil }
        let others = unique.filter { $0.name != answer.name }.prefix(optionCount - 1)
        return QuizRound(answer: answer, options: ([answer] + others).shuffled(using: &generator))
    }

    static func makeRound(from pool: [SoundItem], avoiding previous: SoundItem? = nil) -> QuizRound? {
        var generator = SystemRandomNumberGenerator()
        return makeRound(from: pool, avoiding: previous, using: &generator)
    }

    /// Pip's Hint: the ids of two wrong answers to take away.
    static func hintRemovals(for round: QuizRound) -> Set<String> {
        Set(round.options.filter { !round.isCorrect($0) }.shuffled().prefix(2).map(\.id))
    }
}
