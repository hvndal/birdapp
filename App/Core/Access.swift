import Foundation

/// App Store product identifiers. Prices are set in App Store Connect, never in code.
enum ProductID {
    static let worldPass = "com.mander.wildear.worldpass"
    static let lanterns = "com.mander.wildear.lantern5"
    static let hints = "com.mander.wildear.hint10"
    static let lanternsPerPurchase = 5
    static let hintsPerPurchase = 10

    static func pack(_ continent: Continent) -> String? {
        guard Continent.land.contains(continent) else { return nil }
        return "com.mander.wildear.continent." + continent.rawValue.replacingOccurrences(of: "-", with: "")
    }

    static var packs: [String] { Continent.land.compactMap(pack) }
    static var consumables: [String] { [lanterns, hints] }
    static var all: [String] { [worldPass] + packs + consumables }
}

/// What the player has bought (non-consumables only).
struct Entitlements: Equatable, Sendable {
    var owned: Set<String> = []

    var hasWorldPass: Bool { owned.contains(ProductID.worldPass) }

    func isUnlocked(_ item: SoundItem) -> Bool {
        if item.tier == .free || hasWorldPass { return true }
        guard let continent = item.continent, let pack = ProductID.pack(continent) else { return false }
        return owned.contains(pack)
    }
}

/// Consumables. Both can be earned by playing, so nobody has to buy them.
struct Wallet: Codable, Equatable, Sendable {
    static let crittersPerLantern = 10
    static let rightAnswersPerHint = 5

    private(set) var lanterns = 1
    private(set) var hints = 3
    private var newCritters = 0
    private var rightAnswers = 0
    private var granted: Set<String> = []

    mutating func earnedNewCritter() {
        newCritters += 1
        if newCritters % Self.crittersPerLantern == 0 { lanterns += 1 }
    }

    mutating func earnedRightAnswer() {
        rightAnswers += 1
        if rightAnswers % Self.rightAnswersPerHint == 0 { hints += 1 }
    }

    mutating func spendLantern() -> Bool {
        guard lanterns > 0 else { return false }
        lanterns -= 1
        return true
    }

    mutating func spendHint() -> Bool {
        guard hints > 0 else { return false }
        hints -= 1
        return true
    }

    /// Adds a purchased bundle once per transaction. Returns false for unknown or repeated ones.
    @discardableResult
    mutating func credit(productID: String, transactionID: String) -> Bool {
        guard ProductID.consumables.contains(productID), granted.insert(transactionID).inserted else { return false }
        if productID == ProductID.lanterns { lanterns += ProductID.lanternsPerPurchase }
        else { hints += ProductID.hintsPerPurchase }
        return true
    }
}
