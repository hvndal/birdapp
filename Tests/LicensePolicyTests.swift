import XCTest
@testable import WildEar

final class LicensePolicyTests: XCTestCase {
    func testAllowedLicenses() {
        for license in ["CC0", "CC0 1.0", "Public domain", "PD", "CC BY 4.0", "CC BY 3.0", "cc-by-2.0"] {
            XCTAssertTrue(LicensePolicy.isAllowed(license), license)
        }
    }

    func testRejectedLicenses() {
        for license in ["CC BY-NC 4.0", "CC BY-ND 4.0", "CC BY-SA 4.0", "CC BY-NC-SA 3.0",
                        "CC BY NonCommercial 4.0", "CC BY-ShareAlike 3.0", "Not public domain",
                        "PD-US", "CC BY", "CC BY 4.0 sa", "CC0 2.0",
                        "All rights reserved", "", "Unknown", "GFDL"] {
            XCTAssertFalse(LicensePolicy.isAllowed(license), license)
        }
    }

    func testDecodeDropsDisallowedSounds() throws {
        let json = """
        {"sounds":[
         {"id":"a","name":"Robin","scientificName":null,"category":"birds",
          "audioURL":"https://example.org/a.mp3","license":"CC BY 4.0","author":"A",
          "sourceURL":"https://example.org/a"},
         {"id":"b","name":"Crow","scientificName":null,"category":"birds",
          "audioURL":"https://example.org/b.mp3","license":"CC BY-NC 4.0","author":"B",
          "sourceURL":"https://example.org/b"}
        ]}
        """
        let items = CatalogLoader.decode(Data(json.utf8))
        XCTAssertEqual(items.map(\.id), ["a"])
    }
}
