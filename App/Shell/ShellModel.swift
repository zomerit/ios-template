import Network
import Observation
import WebKit

/// Owns the one `WKWebView`, its delegates, the bridge, and which screen shows: the launch
/// overlay, the native sign-in screen, the web app, or the offline view. Created once by
/// `ShellApp`; views read `phase` and call its actions.
///
/// The web app decides who is signed in (RFC 0135 P1). The sign-in screen shows only when the
/// page asks for it (`signIn`) or ends its session (`signedOut`).
@MainActor
@Observable
final class ShellModel {
    enum Phase: Equatable {
        case launching
        case signIn
        case web
        case offline(String)
    }

    private(set) var phase: Phase = .launching
    let webView: WKWebView
    let auth = AuthSession()
    let signIn: SignInModel

    @ObservationIgnored private var navigation: WebNavigation?
    @ObservationIgnored private var bridge: NativeBridge?
    @ObservationIgnored private let monitor = NWPathMonitor()
    @ObservationIgnored private var hasLoadedOnce = false
    @ObservationIgnored private var isOnline = true
    /// The page announced contract 2 (`booting`): it will report `ready` or ask for `signIn`.
    @ObservationIgnored private var speaksV2 = false
    @ObservationIgnored private var listening: Set<String> = []
    @ObservationIgnored private var pending: PendingSignIn?
    @ObservationIgnored private var revealTimer: Task<Void, Never>?

    private struct PendingSignIn {
        let authorizeURL: URL
        let continuation: CheckedContinuation<Any?, Never>
    }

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

        signIn = SignInModel(client: AuthClient())

        let navigation = WebNavigation(model: self)
        let bridge = NativeBridge(model: self)
        self.navigation = navigation
        self.bridge = bridge
        webView.navigationDelegate = navigation
        webView.uiDelegate = navigation
        controller.add(bridge, name: NativeBridge.handlerName)

        signIn.onSignedIn = { [weak self] in self?.didSignIn() }
        signIn.onSignInAnotherWay = { [weak self] in await self?.signInWithSheet() }

        startMonitoring()
        load()
    }

    // MARK: - Loading

    func load() {
        speaksV2 = false
        listening = []
        webView.load(URLRequest(url: AppConfig.webURL))
    }

    /// _Try again_ from the offline view. A failed first load leaves `webView.url` nil, so a
    /// plain `reload()` would do nothing — start over in that case.
    func reload() {
        phase = .launching
        if webView.url == nil { load() } else { webView.reload() }
    }

    /// A universal link (`https://<webHost>/…`) or a `<urlScheme>://<path>` link. While the web app
    /// is up and listens for `openUrl`, it routes the link itself — no reload. Anything else is
    /// ignored: the shell never navigates the web view to a foreign host.
    func open(_ url: URL) {
        guard let target = Self.webTarget(for: url) else { return }
        if phase == .web, listening.contains("openUrl") {
            NativeBridge.emit("openUrl", ["url": target.absoluteString], in: webView)
        } else {
            webView.load(URLRequest(url: target))
        }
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

    /// The app came to the front or left it (from `ShellApp`'s scene phase).
    func appStateChanged(active: Bool) {
        guard listening.contains("appState") else { return }
        NativeBridge.emit("appState", ["state": active ? "active" : "background"], in: webView)
    }

    // MARK: - The page's signals (bridge contract 2)

    func pageIsBooting() {
        speaksV2 = true
        revealTimer?.cancel()
    }

    /// Signed in and on screen: reveal the web app.
    func pageIsReady() {
        revealTimer?.cancel()
        signIn.finish()
        phase = .web
    }

    func pageListens(to event: String) {
        listening.insert(event)
    }

    /// `signIn` from the page. A contract-2 page gets the native screen; an older one the system
    /// sheet, as RFC 0094 did. Only one sign-in waits at a time — a newer page's call replaces it.
    func requestSignIn(authorizeURL: URL) async -> Any? {
        guard speaksV2 else {
            guard let callback = await auth.signIn(authorizeURL: authorizeURL) else { return nil }
            return ["callbackUrl": callback.absoluteString]
        }
        pending?.continuation.resume(returning: nil)
        revealTimer?.cancel()
        signIn.prepare()
        phase = .signIn
        return await withCheckedContinuation { continuation in
            pending = PendingSignIn(authorizeURL: authorizeURL, continuation: continuation)
        }
    }

    /// The session ended in the web app (RFC 0135 §5.4): show the sign-in screen at once, leave
    /// nothing of this person behind, and load the web app afresh behind the screen.
    func pageSignedOut() {
        signIn.prepare()
        phase = .signIn
        Task {
            await clearWebsiteData()
            load()
        }
    }

    // MARK: - Native sign-in

    /// The sign-in screen put the refresh cookie in the web view's store: hand over to the page,
    /// which turns it into a session and reports `ready`.
    private func didSignIn() {
        if let pending {
            self.pending = nil
            pending.continuation.resume(returning: ["session": "cookie"])
        } else {
            load()
        }
        // An app that never reports `ready` (it failed to boot) must not leave the form up forever.
        revealAfter(seconds: 15)
    }

    /// "Sign in another way": the system sheet with the page's own authorize URL and PKCE verifier.
    private func signInWithSheet() async {
        guard let pending else { return }
        guard let callback = await auth.signIn(authorizeURL: pending.authorizeURL) else { return }
        self.pending = nil
        pending.continuation.resume(returning: ["callbackUrl": callback.absoluteString])
        revealAfter(seconds: 15)
    }

    private func clearWebsiteData() async {
        let store = WKWebsiteDataStore.default()
        await store.removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast)
    }

    private func revealAfter(seconds: Double) {
        revealTimer?.cancel()
        revealTimer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled, let self, self.phase != .web else { return }
            self.signIn.finish()
            self.phase = .web
        }
    }

    // MARK: - Navigation callbacks

    func didFinishLoad() {
        hasLoadedOnce = true
        guard phase == .launching else { return }
        // A contract-2 page reports `ready` or asks to sign in; an older page is revealed on load.
        // Its `booting` message may land just after this callback, hence the grace period — and a
        // contract-2 page that never reports gets revealed eventually rather than never.
        revealAfter(seconds: speaksV2 ? 20 : 0.6)
    }

    /// Only the first load owns the screen. After the page is up, a failed navigation is the
    /// web app's to report — `WKWebView` keeps the current page rather than showing an error.
    func didFailLoad(_ error: Error) {
        let nsError = error as NSError
        guard nsError.code != NSURLErrorCancelled, !hasLoadedOnce, phase != .signIn else { return }
        phase = .offline(isOnline ? error.localizedDescription : "You're offline.")
    }

    /// While the sign-in screen is up, the web view stays on the web host — the provider's
    /// end-session page that `logout()` opens dies here (RFC 0135 P3).
    func allowsNavigation(to url: URL) -> Bool {
        phase != .signIn || url.host?.lowercased() == AppConfig.webHost
    }

    /// iOS reclaimed the web content process (memory pressure): start the page again.
    func webContentProcessDidTerminate() {
        load()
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
