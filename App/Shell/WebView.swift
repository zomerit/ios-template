import SwiftUI
import WebKit

/// Hosts the model's one `WKWebView`. Delegates and script handlers are wired in `ShellModel`,
/// so re-rendering this view never re-registers anything.
struct WebView: UIViewRepresentable {
    let model: ShellModel

    func makeUIView(context: Context) -> WKWebView {
        model.webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {}
}

/// Navigation policy (RFC 0094 §5.3): the web host and un-tapped navigations (redirects, the
/// sign-in round trip) stay inside; tapped foreign links, `target="_blank"` and non-web
/// schemes leave for Safari or the matching system app.
@MainActor
final class WebNavigation: NSObject, WKNavigationDelegate, WKUIDelegate {
    private weak var model: ShellModel?

    init(model: ShellModel) {
        self.model = model
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        guard let url = navigationAction.request.url else { return decisionHandler(.allow) }
        let isMainFrame = navigationAction.targetFrame?.isMainFrame ?? true
        if isMainFrame, model?.allowsNavigation(to: url) == false {
            return decisionHandler(.cancel)
        }
        let scheme = url.scheme?.lowercased() ?? ""

        if scheme != "http", scheme != "https" {
            try? ExternalLinks.open(url) // mailto:, tel:, sms: — refused silently otherwise
            return decisionHandler(.cancel)
        }

        let isForeign = url.host?.lowercased() != AppConfig.webHost
        let isTap = navigationAction.navigationType == .linkActivated
        let isTopLevel = navigationAction.targetFrame?.isMainFrame ?? true
        if isForeign, isTap, isTopLevel {
            try? ExternalLinks.open(url)
            return decisionHandler(.cancel)
        }
        decisionHandler(.allow)
    }

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if let url = navigationAction.request.url { try? ExternalLinks.open(url) }
        return nil
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        model?.didFinishLoad()
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        model?.didFailLoad(error)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        model?.didFailLoad(error)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        model?.webContentProcessDidTerminate()
    }
}
