import WebKit

enum BridgeError: LocalizedError {
    case unsupported
    case badParams

    var errorDescription: String? {
        switch self {
        case .unsupported: return "unsupported"
        case .badParams: return "bad-params"
        }
    }
}

/// Receives `{ id, method, params }` from the page, runs the capability, and settles the
/// promise. Messages from a frame that is not the main frame on the web host are dropped.
@MainActor
final class NativeBridge: NSObject, WKScriptMessageHandler {
    static let handlerName = "sapilon"

    private weak var model: ShellModel?

    init(model: ShellModel) {
        self.model = model
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == Self.handlerName,
              let webView = message.webView,
              message.frameInfo.isMainFrame,
              message.frameInfo.request.url?.host?.lowercased() == AppConfig.webHost,
              let body = message.body as? [String: Any],
              let id = body["id"] as? String,
              let method = body["method"] as? String
        else { return }
        let params = body["params"] as? [String: Any] ?? [:]

        Task { @MainActor in
            let outcome: [String: Any]
            do {
                outcome = ["result": try await dispatch(method, params) ?? NSNull()]
            } catch {
                outcome = ["error": error.localizedDescription]
            }
            settle(id: id, outcome: outcome, in: webView)
        }
    }

    private func dispatch(_ method: String, _ params: [String: Any]) async throws -> Any? {
        switch method {
        case "haptic":
            try Haptics.play(params["kind"] as? String ?? "")
            return nil

        case "openExternal":
            guard let raw = params["url"] as? String, let url = URL(string: raw) else { throw BridgeError.badParams }
            try ExternalLinks.open(url)
            return nil

        case "signIn":
            guard let raw = params["authorizeUrl"] as? String, let url = URL(string: raw),
                  url.scheme?.lowercased() == "https"
            else { throw BridgeError.badParams }
            guard let model, let callback = await model.auth.signIn(authorizeURL: url) else { return nil }
            return ["callbackUrl": callback.absoluteString]

        case "info":
            return [
                "platform": "ios",
                "version": AppConfig.bridgeVersion,
                "appVersion": AppConfig.appVersion,
                "build": AppConfig.buildNumber,
                "webHost": AppConfig.webHost,
            ]

        default:
            throw BridgeError.unsupported
        }
    }

    private func settle(id: String, outcome: [String: Any], in webView: WKWebView) {
        guard let outcomeData = try? JSONSerialization.data(withJSONObject: outcome),
              let outcomeJSON = String(data: outcomeData, encoding: .utf8)
        else { return }
        let script = "window.sapilonNative && window.sapilonNative._settle(\(BridgeScript.jsString(id)), \(outcomeJSON));"
        webView.evaluateJavaScript(script)
    }
}
