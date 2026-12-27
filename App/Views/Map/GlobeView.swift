import SwiftUI
import WebKit

/// A pin standing on the globe.
struct GlobePin: Encodable, Equatable {
    /// A country code, "sea" or "dreamland".
    let id: String
    let lon: Double
    let lat: Double
    let label: String
    var photo: String?
    var mark: String?
    var singing = false
}

/// Everything the globe draws that depends on the player.
struct GlobeState: Encodable, Equatable {
    var clarity: [String: Double] = [:]
    var pins: [GlobePin] = []
    /// The country whose border glows.
    var selected: String?
    /// The region whose border glows.
    var region: String?
    /// The old-television look.
    var crt = true
    var paused = true
    var still = false
}

enum GlobeTap {
    case pin(String)
    case point(lon: Double, lat: Double, zoom: Double)
}

/// The renderer lives in world.html (built from docs/brand/world). This holds the web view,
/// sends it the player's progress and hears back where they tapped.
@MainActor
final class GlobeController: NSObject, ObservableObject, WKScriptMessageHandler, WKNavigationDelegate {
    var onTap: ((GlobeTap) -> Void)?
    private(set) var webView: WKWebView?
    private var countries: [MapCountry] = []
    private var regions: [Region] = []
    private var state = GlobeState()
    private var isReady = false
    /// False until the page has drawn the world, for the placeholder over it.
    @Published private(set) var isDrawn = false
    /// Where the camera was last sent, kept so a page that is still loading can be turned there.
    private var target: (lon: Double, lat: Double, span: Double)?

    private struct Outline: Encodable {
        let id: String
        let n: String
        let country: String
        let ctr: [Double]
        let r: [[[Double]]]
    }

    private struct Land: Encodable {
        let c: String
        let n: String
        let ctr: [Double]
        let r: [[[Double]]]
    }

    func makeWebView(countries: [MapCountry], regions: [Region]) -> WKWebView {
        if let webView { return webView }
        self.countries = countries
        self.regions = regions
        let configuration = WKWebViewConfiguration()
        configuration.userContentController.add(WeakHandler(self), name: "world")
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.navigationDelegate = self
        view.isOpaque = false
        view.backgroundColor = .clear
        view.scrollView.isScrollEnabled = false
        view.scrollView.contentInsetAdjustmentBehavior = .never
        webView = view
        load()
        return view
    }

    func update(_ next: GlobeState) {
        guard next != state else { return }
        state = next
        sendState()
    }

    /// Turns the globe to a place. `span` is how many degrees should be easy to see.
    func fly(lon: Double, lat: Double, span: Double) {
        target = (lon, lat, span)
        run("window.app.fly(\(lon),\(lat),\(span))")
    }

    func zoom(by factor: Double) {
        run("window.app.zoom(\(factor))")
    }

    private func load() {
        isReady = false
        guard let url = Bundle.main.url(forResource: "world", withExtension: "html"),
              let html = try? String(contentsOf: url, encoding: .utf8) else { return }
        webView?.loadHTMLString(html, baseURL: nil)
    }

    private func run(_ script: String) {
        guard isReady else { return }
        webView?.evaluateJavaScript(script)
    }

    private func json<T: Encodable>(_ value: T) -> String? {
        (try? JSONEncoder().encode(value)).flatMap { String(data: $0, encoding: .utf8) }
    }

    private func sendState() {
        if let text = json(state) { run("window.app.state(\(text))") }
    }

    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any], let type = body["type"] as? String else { return }
        switch type {
        case "ready":
            isReady = true
            isDrawn = true
            let lands = countries.map { Land(c: $0.code, n: countryName($0.code), ctr: $0.center, r: $0.rings) }
            if let text = json(lands) { run("window.app.world(\(text))") }
            let outlines = regions.map {
                Outline(id: $0.id, n: $0.name, country: $0.country, ctr: $0.center, r: $0.rings)
            }
            if let text = json(outlines) { run("window.app.regions(\(text))") }
            sendState()
            if let target { fly(lon: target.lon, lat: target.lat, span: target.span) }
            #if DEBUG
            // A simulator without graphics hardware stalls under a globe that redraws every frame,
            // so for its screenshot the picture is held once the camera has arrived.
            if DemoShot.current == .map {
                run("setTimeout(function hold(){if(view.fly||lift<1)setTimeout(hold,500);else frozen=true},6000)")
            }
            #endif
        case "pin":
            if let id = body["id"] as? String { onTap?(.pin(id)) }
        case "tap":
            if let lon = body["lon"] as? Double, let lat = body["lat"] as? Double {
                onTap?(.point(lon: lon, lat: lat, zoom: body["zoom"] as? Double ?? 1))
            }
        case "lost":
            load()
        default:
            break
        }
    }

    /// iOS may drop the web process to save memory; draw the world again.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        isDrawn = false
        load()
    }

    /// The content controller keeps its handlers alive, so hand it one that holds nothing.
    private final class WeakHandler: NSObject, WKScriptMessageHandler {
        weak var target: GlobeController?
        init(_ target: GlobeController) { self.target = target }
        func userContentController(_ userContentController: WKUserContentController,
                                   didReceive message: WKScriptMessage) {
            target?.userContentController(userContentController, didReceive: message)
        }
    }
}

struct GlobeView: UIViewRepresentable {
    let controller: GlobeController
    let countries: [MapCountry]
    let regions: [Region]

    func makeUIView(context: Context) -> WKWebView {
        controller.makeWebView(countries: countries, regions: regions)
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
