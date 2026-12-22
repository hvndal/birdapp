import XCTest
@testable import WildEar

final class SoundBookTests: XCTestCase {
    private func item(_ id: String, name: String? = nil) -> SoundItem {
        SoundItem(id: id, name: name ?? id, scientificName: nil, category: .birds,
                  audioURL: URL(string: "https://example.org/\(id).mp3")!,
                  license: "CC0", author: "A", sourceURL: URL(string: "https://example.org/\(id)")!)
    }

    func testCollectsOnFirstFullListenOnly() {
        var book = SoundBook()
        XCTAssertEqual(book.level(for: "a"), .unmet)
        XCTAssertTrue(book.finishedListening(to: "a"))
        XCTAssertFalse(book.finishedListening(to: "a"))
        XCTAssertEqual(book.record(for: "a")?.listens, 2)
    }

    func testLevels() {
        var book = SoundBook()
        book.guessedRight("a")
        XCTAssertEqual(book.level(for: "a"), .unmet, "guessing alone never collects")
        book.finishedListening(to: "a")
        book.guessedRight("a"); book.guessedRight("a")
        XCTAssertEqual(book.level(for: "a"), .learned)
        for _ in 0..<3 { book.guessedRight("a") }
        XCTAssertEqual(book.level(for: "a"), .learned, "friend also needs 3 listens")
        book.finishedListening(to: "a"); book.finishedListening(to: "a")
        XCTAssertEqual(book.level(for: "a"), .friend)
    }

    func testProgressAndCodableRoundTrip() throws {
        var book = SoundBook()
        book.finishedListening(to: "a", on: Date(timeIntervalSince1970: 1_000))
        let progress = book.progress(in: [item("a"), item("b")])
        XCTAssertEqual(progress.collected, 1)
        XCTAssertEqual(progress.total, 2)
        let copy = try JSONDecoder().decode(SoundBook.self, from: JSONEncoder().encode(book))
        XCTAssertEqual(copy, book)
    }

    func testQuizRoundHasFourDistinctNamesAndAvoidsRepeat() {
        let pool = ["a", "b", "c", "d", "e"].map { item($0) } + [item("a2", name: "a")]
        for _ in 0..<50 {
            let round = Quiz.makeRound(from: pool, avoiding: item("a"))!
            XCTAssertEqual(Set(round.options.map(\.name)).count, 4)
            XCTAssertNotEqual(round.answer.name, "a")
            XCTAssertTrue(round.options.contains(round.answer))
        }
        XCTAssertNil(Quiz.makeRound(from: Array(pool.prefix(3))))
        XCTAssertFalse(Quiz.canPlay(Array(pool.prefix(3))))
    }

    func testFlavorIsStable() {
        XCTAssertEqual(Flavor.stableIndex("abc", count: 8), Flavor.stableIndex("abc", count: 8))
        XCTAssertLessThan(Flavor.moodIndex(for: item("a")), Flavor.moodCount)
        XCTAssertEqual(Flavor.stableIndex("abc", count: 0), 0)
        let sounds = [item("a"), item("b")]
        let day = Date(timeIntervalSince1970: 86_400 * 100 + 3_600)
        XCTAssertEqual(Flavor.todaysVisitor(from: sounds, on: day),
                       Flavor.todaysVisitor(from: sounds, on: day))
        XCTAssertNil(Flavor.todaysVisitor(from: []))
    }
}
