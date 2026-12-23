import XCTest
@testable import WildEar

final class GameLogicTests: XCTestCase {
    private func item(_ id: String, country: String? = "BR", continent: Continent = .southAmerica,
                      tier: Tier = .free, license: String = "CC0", time: TimeOfDay? = nil) -> SoundItem {
        var sound = SoundItem(id: id, name: id, scientificName: nil, category: .birds,
                              audioURL: URL(string: "https://example.org/\(id).mp3")!,
                              license: license, author: "A", sourceURL: URL(string: "https://example.org/\(id)")!)
        sound.country = country
        sound.continent = continent
        sound.tier = tier
        sound.timeOfDay = time
        return sound
    }

    private let square = MapCountry(code: "BR", name: "Brazil", continent: .southAmerica, center: [0, 0],
                                    rings: [[[-10, -10], [10, -10], [10, 10], [-10, 10]]])

    func testDecodeDefaultsAndPaywallRules() {
        let json = """
        {"version":2,"sounds":[
         {"id":"a","name":"A","category":"birds","audioURL":"https://x.org/a.m4a","license":"CC BY 4.0",
          "author":"A","sourceURL":"https://x.org/a","tier":"pass",
          "photo":{"url":"https://x.org/p.jpg","license":"CC BY-NC 4.0","author":"B","sourceURL":"https://x.org/p"}},
         {"id":"b","name":"B","category":"birds","audioURL":"bundle:b.m4a","license":"CC0",
          "author":"A","sourceURL":"https://x.org/b","tier":"pass","continent":"north-america","names":{"de":"Bee"}},
         {"id":"broken","category":"nope"},
         {"id":"c","name":"C","category":"birds","audioURL":"https://x.org/c.m4a","license":"CC BY-NC 4.0",
          "author":"A","sourceURL":"https://x.org/c"}
        ]}
        """
        let sounds = CatalogLoader.decode(Data(json.utf8))
        XCTAssertEqual(sounds.map(\.id), ["a", "b"])
        XCTAssertEqual(sounds[0].tier, .free, "CC BY is never paywalled")
        XCTAssertNil(sounds[0].photo, "non-commercial photo is dropped")
        XCTAssertEqual(sounds[1].tier, .pass)
        XCTAssertEqual(sounds[1].continent, .northAmerica)
        XCTAssertEqual(sounds[1].audioURL.scheme, "bundle")
        XCTAssertEqual(sounds[1].displayName(language: "de-AT"), "Bee")
        XCTAssertEqual(sounds[1].displayName(language: "fr"), "B")
    }

    func testLanguageCandidates() {
        XCTAssertEqual(LanguageMatch.candidates(for: "zh-TW"), ["zh-Hant"])
        XCTAssertEqual(LanguageMatch.candidates(for: "zh-Hans-CN"), ["zh-Hans"])
        XCTAssertEqual(LanguageMatch.candidates(for: "no"), ["nb"])
        XCTAssertEqual(LanguageMatch.candidates(for: "es-MX"), ["es-MX", "es"])
        XCTAssertEqual(LanguageMatch.candidates(for: "en-GB"), [])
    }

    func testEntitlements() {
        let locked = item("a", tier: .pass)
        XCTAssertFalse(Entitlements().isUnlocked(locked))
        XCTAssertTrue(Entitlements(owned: [ProductID.worldPass]).isUnlocked(locked))
        XCTAssertTrue(Entitlements(owned: [ProductID.pack(.southAmerica)!]).isUnlocked(locked))
        XCTAssertFalse(Entitlements(owned: [ProductID.pack(.europe)!]).isUnlocked(locked))
        XCTAssertEqual(ProductID.pack(.northAmerica), "com.mander.wildear.continent.northamerica")
        XCTAssertNil(ProductID.pack(.ocean))
        XCTAssertEqual(ProductID.all.count, 9)
    }

    func testWalletEarnsSpendsAndCreditsOnce() {
        var wallet = Wallet()
        XCTAssertTrue(wallet.spendLantern())
        XCTAssertFalse(wallet.spendLantern())
        for _ in 0..<Wallet.crittersPerLantern { wallet.earnedNewCritter() }
        XCTAssertEqual(wallet.lanterns, 1)
        XCTAssertTrue(wallet.credit(productID: ProductID.hints, transactionID: "1"))
        XCTAssertFalse(wallet.credit(productID: ProductID.hints, transactionID: "1"))
        XCTAssertFalse(wallet.credit(productID: ProductID.worldPass, transactionID: "2"))
        XCTAssertEqual(wallet.hints, 13)
    }

    func testFogAndPassport() {
        let empty = MapCountry(code: "PY", name: "Paraguay", continent: .southAmerica, center: [0, 0], rings: [])
        let sounds = [item("a"), item("b"), item("c"), item("d")]
        var state = PlayerState()
        var clarity = state.exploration.clarity(countries: [square, empty], sounds: sounds, book: state.book)
        XCTAssertEqual(clarity["BR"], 0)
        XCTAssertEqual(clarity["PY"], 0)
        XCTAssertTrue(state.collect("a"))
        clarity = state.exploration.clarity(countries: [square, empty], sounds: sounds, book: state.book)
        XCTAssertEqual(clarity["BR"], 0.5)
        XCTAssertEqual(clarity["PY"]!, 0.75, accuracy: 0.001)
        XCTAssertTrue(state.lightCountry("BR"))
        XCTAssertFalse(state.lightCountry("BR"), "already clear")
        XCTAssertEqual(Passport.countries(sounds: sounds, book: state.book),
                       [PassportStamp(id: "BR", collected: 1, total: 4)])
        XCTAssertEqual(Passport.continents(sounds: sounds, book: state.book).map(\.id), ["south-america"])
        state.exploration.homeCountry = "PY"
        XCTAssertTrue(state.exploration.isCleared("PY"))
    }

    func testMapHitTestAndCamera() {
        let map = WorldMap(countries: [square])
        XCTAssertEqual(map.country(lon: 0, lat: 0)?.code, "BR")
        XCTAssertNil(map.country(lon: 20, lat: 0))
        let camera = MapCamera.focus(lon: 30, lat: 10, zoom: 4)
        let p = camera.screen(lon: 33, lat: 12, width: 393, height: 700)
        let back = camera.coordinate(screenX: p.x, screenY: p.y, width: 393, height: 700)
        XCTAssertEqual(back.lon, 33, accuracy: 0.0001)
        XCTAssertEqual(back.lat, 12, accuracy: 0.0001)
        let pushed = MapCamera(x: -500, y: 900, zoom: 99).clamped(width: 393, height: 700)
        XCTAssertEqual(pushed.zoom, MapCamera.maxZoom)
        let edge = pushed.coordinate(screenX: 0, screenY: 700, width: 393, height: 700)
        XCTAssertEqual(edge.lon, -180, accuracy: 0.0001)
        XCTAssertEqual(edge.lat, -90, accuracy: 0.0001)
    }

    func testRadioSkipsLockedAndWraps() {
        let sounds = [item("a"), item("b"), item("c"), item("d", tier: .pass)]
        var queue = RadioQueue.tune(.continent(.southAmerica), mood: .any, from: sounds, entitlements: Entitlements())!
        XCTAssertEqual(Set(queue.items.map(\.id)), ["a", "b", "c"])
        let first = queue.current
        for _ in 0..<3 { queue.next() }
        XCTAssertEqual(queue.current, first)
        queue.previous(); queue.next()
        XCTAssertEqual(queue.current, first)
        XCTAssertNil(RadioQueue.tune(.everywhere, mood: .night, from: sounds, entitlements: Entitlements()))
    }

    func testFlashDeckSchedulesMissesSooner() {
        var deck = FlashDeck()
        let now = Date(timeIntervalSince1970: 1_000_000)
        deck.answer("a", knew: true, now: now)
        deck.answer("b", knew: false, now: now)
        let sounds = [item("a"), item("b"), item("c")]
        XCTAssertEqual(deck.session(from: sounds, now: now).map(\.id), ["c"])
        XCTAssertEqual(deck.session(from: sounds, now: now.addingTimeInterval(120)).map(\.id), ["b", "c"])
        XCTAssertEqual(deck.session(from: sounds, now: now.addingTimeInterval(200_000)).map(\.id), ["b", "a", "c"])
    }

    func testMixAndCollectRuleAndHint() {
        var mix = Mix()
        for id in ["a", "b", "c", "d"] { XCTAssertTrue(mix.add(id)) }
        XCTAssertFalse(mix.add("e"))
        mix.setVolume(7, for: "a")
        XCTAssertEqual(mix.tracks[0].volume, 1)
        mix.remove("a")
        XCTAssertFalse(mix.add("b"), "no duplicates")
        XCTAssertFalse(CollectRule.reached(elapsed: 3, duration: 8))
        XCTAssertTrue(CollectRule.reached(elapsed: 7.6, duration: 8))
        XCTAssertTrue(CollectRule.reached(elapsed: 20, duration: 300))
        XCTAssertTrue(CollectRule.reached(elapsed: 20, duration: nil))
        XCTAssertFalse(CollectRule.reached(elapsed: 19, duration: .nan))
        let round = Quiz.makeRound(from: ["a", "b", "c", "d"].map { item($0) })!
        let removed = Quiz.hintRemovals(for: round)
        XCTAssertEqual(removed.count, 2)
        XCTAssertFalse(removed.contains(round.answer.id))
    }

    func testStateSurvivesUnknownAndMissingFields() throws {
        let decoded = try JSONDecoder().decode(PlayerState.self, from: Data("{\"mixes\":[],\"future\":1}".utf8))
        XCTAssertEqual(decoded, PlayerState())
        var state = PlayerState()
        _ = state.collect("a", on: Date(timeIntervalSince1970: 5))
        XCTAssertEqual(try JSONDecoder().decode(PlayerState.self, from: JSONEncoder().encode(state)), state)
    }

    func testTourGoesContinentByContinentAndWestToEast() {
        func land(_ code: String, _ continent: Continent, _ lon: Double) -> MapCountry {
            MapCountry(code: code, name: code, continent: continent, center: [lon, 0], rings: [])
        }
        let map = WorldMap(countries: [land("IN", .asia, 79), land("KE", .africa, 38),
                                       land("GH", .africa, -1), land("XX", .africa, 0)])
        XCTAssertEqual(map.tour(of: ["IN", "KE", "GH"]).map(\.code), ["GH", "KE", "IN"])
    }

    func testRegionKnowsWhatIsInsideIt() {
        let data = Data(#"""
        {"regions":[{"id":"box","country":"IN","name":"Box","tagline":"t","center":[1,1],"wildlife":"w",
        "history":[{"when":"then","text":"x"}],"sources":[],"rings":[[[0,0],[2,0],[2,2],[0,2]]]}]}
        """#.utf8)
        let region = Regions.decode(data)[0]
        XCTAssertTrue(region.contains(lon: 1, lat: 1))
        XCTAssertFalse(region.contains(lon: 3, lat: 1))
        XCTAssertEqual(region.span, 2)
    }

    func testCountryStoriesDecodeByCode() {
        let data = Data(#"""
        {"countries":{"AR":{"tagline":"t","history":[{"when":"then","text":"x"}],"wildlife":"w","sources":[]}}}
        """#.utf8)
        XCTAssertEqual(CountryStory.decode(data)["AR"]?.history.first?.when, "then")
    }

    #if os(iOS)
    func testGlobePageShipsWithTheApp() throws {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "world", withExtension: "html"))
        XCTAssertTrue(try String(contentsOf: url, encoding: .utf8).contains("window.app"))
    }
    #endif
}
