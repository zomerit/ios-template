import Foundation

/// Values from `Config/App.xcconfig`, read through the bundle's Info.plist. Nothing here is
/// hard-coded: the bootstrap writes the xcconfig, the build substitutes it into the plist.
enum AppConfig {
    static let webHost: String = string("WebHost").lowercased()

    /// The one address the shell loads (the project's Live address). A shell with no valid
    /// address must not launch quietly — the failure names the line to fix.
    static let webURL: URL = {
        let raw = string("WebURL")
        guard let url = URL(string: raw), url.scheme?.lowercased() == "https", url.host != nil else {
            fatalError(
                "WebURL is '\(raw)'. Set WEB_URL in ios/Config/App.xcconfig as https:/$()/your-host — the empty $() keeps // out of a comment."
            )
        }
        return url
    }()

    /// Where the app's api answers, on the web host (`API_PATH`, `/api` by default) — the sign-in
    /// screen posts there, so the refresh cookie it gets back belongs to the web view's origin.
    static let apiBase: URL = {
        var path = string("ApiPath")
        if path.isEmpty { path = "/api" }
        if !path.hasPrefix("/") { path = "/" + path }
        return URL(string: "https://\(webHost)\(path)")!
    }()

    static let urlScheme: String = string("URLScheme").lowercased()
    static let displayName: String = string("CFBundleDisplayName")
    static let appVersion: String = string("CFBundleShortVersionString")
    static let buildNumber: String = string("CFBundleVersion")

    /// The bridge contract version (RFC 0094 §5.5, RFC 0135 §6), not the app's version.
    static let bridgeVersion = "2"

    private static func string(_ key: String) -> String {
        (Bundle.main.object(forInfoDictionaryKey: key) as? String) ?? ""
    }
}
