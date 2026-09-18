import AuthenticationServices
import UIKit

/// `signIn` — the system sign-in sheet (RFC 0094 §5.6). The page hands over its authorize URL;
/// the sheet runs the provider's flow with Safari's cookies and passkeys; when the provider
/// redirects to `https://<webHost>/login-callback` (a universal link), the sheet closes and the
/// callback URL goes back to the page, which redeems the code with the PKCE verifier it kept.
///
/// This type never reads the callback's query and never sees a token. A cancelled sheet, or an
/// associated domain that is not set up yet, resolves `nil` and the page signs in the ordinary way.
@MainActor
final class AuthSession: NSObject, ASWebAuthenticationPresentationContextProviding {
    private var current: ASWebAuthenticationSession?

    func signIn(authorizeURL: URL) async -> URL? {
        current?.cancel()
        return await withCheckedContinuation { continuation in
            let session = ASWebAuthenticationSession(
                url: authorizeURL,
                callback: .https(host: AppConfig.webHost, path: "/login-callback")
            ) { url, error in
                continuation.resume(returning: error == nil ? url : nil)
            }
            session.presentationContextProvider = self
            session.prefersEphemeralWebBrowserSession = false // Safari's saved sign-ins are the point
            current = session
            if !session.start() {
                current = nil
                continuation.resume(returning: nil)
            }
        }
    }

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow) ?? ASPresentationAnchor()
    }
}
