import Network
import Observation
import WebKit

/// Owns the one `WKWebView`, its delegates, the bridge and the launch/offline state. Created
/// once by `ShellApp`; views read `phase` and call `reload()` / `open(_:)`.
@MainActor
@Observable
final class ShellModel {
    enum Phase: Equatable {
        case launching
        case ready
        case offline(String)
    }

    private(set) var phase: Phase = .launching
    let webView: WKWebView
    let auth = AuthSession()

    @ObservationIgnored private var navigation: WebNavigation?
    @ObservationIgnored private var bridge: NativeBridge?
    @ObservationIgnored private let monitor = NWPathMonitor()
    @ObservationIgnored private var hasLoadedOnce = false
    @ObservationIgnored private var isOnline = true

    init() {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default() // keeps the web app's session across launches
        configuration.applicationNameForUserAgent = "SapilonShell/\(AppConfig.bridgeVersion)"
        configuration.allowsInlineMediaPlayback = true

        let controller = WKUserContentController()
        controller.addUserScript(
            WKUserScript(
                source: BridgeScript.source(webHost: AppConfig.webHost),
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            )
        )
        configuration.userContentController = controller

        webView = WKWebView(frame: .zero, configuration: configuration)
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.bounces = false
        webView.isOpaque = false
        webView.backgroundColor = .clear

        let navigation = WebNavigation(model: self)
        let bridge = NativeBridge(model: self)
        self.navigation = navigation
        self.bridge = bridge
        webView.navigationDelegate = navigation
        webView.uiDelegate = navigation
        controller.add(bridge, name: NativeBridge.handlerName)

        startMonitoring()
        load()
    }

    // MARK: - Loading

    func load() {
        webView.load(URLRequest(url: AppConfig.webURL))
    }

    /// _Try again_ from the offline view. A failed first load leaves `webView.url` nil, so a
    /// plain `reload()` would do nothing — start over in that case.
    func reload() {
        phase = .launching
        if webView.url == nil { load() } else { webView.reload() }
    }

    /// A universal link (`https://<webHost>/…`) or a `<urlScheme>://<path>` link. Anything else
    /// is ignored — the shell never navigates the web view to a foreign host.
    func open(_ url: URL) {
        guard let target = Self.webTarget(for: url) else { return }
        webView.load(URLRequest(url: target))
    }

    static func webTarget(for url: URL) -> URL? {
        let scheme = url.scheme?.lowercased()
        if scheme == "https", url.host?.lowercased() == AppConfig.webHost { return url }
        guard scheme == AppConfig.urlScheme,
              var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        else { return nil }
        components.scheme = "https"
        // `app://tasks/12` parses `tasks` as the host — fold it back into the path.
        let host = components.host ?? ""
        components.host = AppConfig.webHost
        components.path = "/" + [host, components.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))]
            .filter { !$0.isEmpty }
            .joined(separator: "/")
        return components.url
    }

    // MARK: - Navigation callbacks

    func didFinishLoad() {
        hasLoadedOnce = true
        phase = .ready
    }

    /// Only the first load owns the screen. After the page is up, a failed navigation is the
    /// web app's to report — `WKWebView` keeps the current page rather than showing an error.
    func didFailLoad(_ error: Error) {
        let nsError = error as NSError
        guard nsError.code != NSURLErrorCancelled, !hasLoadedOnce else { return }
        phase = .offline(isOnline ? error.localizedDescription : "You're offline.")
    }

    // MARK: - Connectivity

    private func startMonitoring() {
        monitor.pathUpdateHandler = { [weak self] path in
            let online = path.status == .satisfied
            Task { @MainActor in self?.connectivityChanged(online: online) }
        }
        monitor.start(queue: DispatchQueue(label: "shell.network"))
    }

    private func connectivityChanged(online: Bool) {
        isOnline = online
        guard !hasLoadedOnce else { return }
        if online, case .offline = phase {
            reload()
        } else if !online, case .launching = phase {
            phase = .offline("You're offline.")
        }
    }
}
