import XCTest
@testable import WildEar

final class DeepLinkTests: XCTestCase {
    func testOpensEveryTab() {
        for link in DeepLink.allCases {
            XCTAssertEqual(DeepLink(url: URL(string: "wildear://\(link.rawValue)")!), link)
        }
        XCTAssertEqual(DeepLink(url: URL(string: "WildEar://Radio")!), .radio)
    }

    func testIgnoresEverythingElse() {
        for text in ["https://radio", "wildear://", "wildear://shop", "wildear:radio"] {
            XCTAssertNil(DeepLink(url: URL(string: text)!), text)
        }
    }
}
