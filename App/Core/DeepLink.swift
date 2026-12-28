import Foundation

/// Links into the app, such as `wildear://radio`, for App Store in-app events and product pages.
enum DeepLink: String, CaseIterable, Sendable {
    case explore, habitats, radio, play, book

    static let scheme = "wildear"

    init?(url: URL) {
        guard url.scheme?.lowercased() == Self.scheme, let host = url.host?.lowercased() else { return nil }
        self.init(rawValue: host)
    }
}
