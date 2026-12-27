import XCTest
@testable import WildEar

final class MotionTests: XCTestCase {
    func testMovingAVoiceShiftsTheRest() {
        var mix = Mix()
        ["a", "b", "c"].forEach { mix.add($0) }
        mix.move("c", to: "a")
        XCTAssertEqual(mix.tracks.map(\.soundID), ["c", "a", "b"])
        mix.move("c", to: "b")
        XCTAssertEqual(mix.tracks.map(\.soundID), ["a", "b", "c"])
        mix.move("a", to: "missing")
        XCTAssertEqual(mix.tracks.map(\.soundID), ["a", "b", "c"])
    }

    func testRatingIsAskedAfterWinsAndOncePerVersion() {
        var prompt = ReviewPrompt()
        for _ in 0..<ReviewPrompt.firstAfter - 1 { prompt.won() }
        XCTAssertFalse(prompt.takePrompt(version: "1.0"))
        prompt.won()
        XCTAssertTrue(prompt.takePrompt(version: "1.0"))
        for _ in 0..<ReviewPrompt.gap { prompt.won() }
        XCTAssertFalse(prompt.takePrompt(version: "1.0"), "never twice for one version")
        XCTAssertTrue(prompt.takePrompt(version: "1.1"))
        XCTAssertFalse(prompt.takePrompt(version: "1.2"), "and not again straight away")
    }

    func testOldSavesStillLoad() throws {
        let state = try JSONDecoder().decode(PlayerState.self, from: Data("{}".utf8))
        XCTAssertEqual(state.reviews, ReviewPrompt())
    }
}
