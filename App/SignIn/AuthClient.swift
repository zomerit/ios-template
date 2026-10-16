import Foundation
import WebKit

/// What the sign-in screen offers (`GET /auth/methods`, RFC 0135 §5.1).
struct AuthMethods: Decodable, Equatable {
    struct PasswordPolicy: Decodable, Equatable {
        var minLength: Int
        var lowercase: Bool
        var uppercase: Bool
        var digits: Bool
        var symbols: Bool
    }

    var password: Bool
    var signUp: String
    var providers: [String]
    var passwordPolicy: PasswordPolicy

    var signUpIsOpen: Bool { signUp == "open" }

    /// Google needs Sign in with Apple beside it on iOS (guideline 4.8); the others are offered.
    var otherProviders: [String] {
        providers.contains("SignInWithApple") ? providers : providers.filter { $0 != "Google" }
    }

    static let fallback = AuthMethods(
        password: true,
        signUp: "invite",
        providers: [],
        passwordPolicy: .init(minLength: 8, lowercase: true, uppercase: true, digits: true, symbols: true)
    )
}

enum PasswordOutcome: Equatable {
    case signedIn
    case newPassword(challenge: String)
    case otherChallenge(String)
}

/// A refusal in the person's words, as the api phrased it (`{ code, message }`).
struct AuthFailure: Error, Decodable, Equatable {
    var code: String
    var message: String

    static let offline = AuthFailure(code: "offline", message: String(localized: "You're offline. Check your connection and try again."))
    static let unknown = AuthFailure(code: "unavailable", message: String(localized: "Sign-in is unavailable right now. Please try again."))
}

/// Talks to the app's own api for the sign-in screen (RFC 0135 §5.3).
///
/// The session it creates belongs to the web view: a signed-in answer carries the sealed refresh
/// cookie and no token, and this client hands that cookie — attributes unchanged — to the web
/// view's cookie store. It never reads a cookie's value, never keeps one, and its URL session
/// stores nothing (RFC 0135 P2, §5.5).
@MainActor
final class AuthClient {
    private let session: URLSession
    private let cookieStore: WKHTTPCookieStore

    init(cookieStore: WKHTTPCookieStore? = nil) {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.urlCache = nil
        configuration.timeoutIntervalForRequest = 30
        session = URLSession(configuration: configuration)
        self.cookieStore = cookieStore ?? WKWebsiteDataStore.default().httpCookieStore
    }

    func methods() async -> AuthMethods {
        guard let (data, response) = try? await session.data(for: request("auth/methods", method: "GET")),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let methods = try? JSONDecoder().decode(AuthMethods.self, from: data)
        else { return .fallback }
        return methods
    }

    func signIn(email: String, password: String) async throws -> PasswordOutcome {
        try await outcome(of: post("auth/password", ["email": email, "password": password]))
    }

    func answerNewPassword(email: String, challenge: String, newPassword: String) async throws -> PasswordOutcome {
        try await outcome(of: post("auth/password/new", ["email": email, "challenge": challenge, "newPassword": newPassword]))
    }

    func forgot(email: String) async throws {
        _ = try await post("auth/password/forgot", ["email": email])
    }

    func reset(email: String, code: String, newPassword: String) async throws {
        _ = try await post("auth/password/reset", ["email": email, "code": code, "newPassword": newPassword])
    }

    /// Starts a sign-up; returns where the code went (`j***@example.com`).
    func signUp(email: String, password: String, firstName: String, lastName: String) async throws -> String {
        let (data, _) = try await post(
            "auth/sign-up",
            ["email": email, "password": password, "firstName": firstName, "lastName": lastName]
        )
        let body = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        return body?["destination"] as? String ?? email
    }

    func confirm(email: String, code: String) async throws {
        _ = try await post("auth/sign-up/confirm", ["email": email, "code": code])
    }

    func resend(email: String) async throws {
        _ = try await post("auth/sign-up/resend", ["email": email])
    }

    // MARK: - Plumbing

    private func request(_ path: String, method: String) -> URLRequest {
        var request = URLRequest(url: AppConfig.apiBase.appendingPathComponent(path))
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        // The api sets the cookie `Secure` for an https origin, and accepts only the app's own.
        request.setValue("https://\(AppConfig.webHost)", forHTTPHeaderField: "Origin")
        return request
    }

    private func post(_ path: String, _ body: [String: String]) async throws -> (Data, HTTPURLResponse) {
        var request = request(path, method: "POST")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch let error as URLError where [.notConnectedToInternet, .networkConnectionLost, .timedOut].contains(error.code) {
            throw AuthFailure.offline
        } catch {
            throw AuthFailure.unknown
        }
        guard let http = response as? HTTPURLResponse else { throw AuthFailure.unknown }
        guard (200 ..< 300).contains(http.statusCode) else {
            throw (try? JSONDecoder().decode(AuthFailure.self, from: data)) ?? AuthFailure.unknown
        }
        return (data, http)
    }

    private func outcome(of answer: (Data, HTTPURLResponse)) async throws -> PasswordOutcome {
        let (data, response) = answer
        let body = (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
        switch body["status"] as? String {
        case "signed-in":
            try await handOverCookies(from: response)
            return .signedIn
        case "new-password-required":
            guard let challenge = body["challenge"] as? String else { throw AuthFailure.unknown }
            return .newPassword(challenge: challenge)
        case "other-challenge":
            return .otherChallenge(body["challengeName"] as? String ?? "")
        default:
            throw AuthFailure.unknown
        }
    }

    /// Copies the response's cookies into the web view's store and waits until they are there —
    /// the page's next request (`/auth/refresh`) must carry them.
    private func handOverCookies(from response: HTTPURLResponse) async throws {
        let headers = response.allHeaderFields.reduce(into: [String: String]()) { fields, entry in
            if let name = entry.key as? String, let value = entry.value as? String { fields[name] = value }
        }
        let url = response.url ?? AppConfig.apiBase
        let cookies = HTTPCookie.cookies(withResponseHeaderFields: headers, for: url)
        guard !cookies.isEmpty else { throw AuthFailure.unknown }
        for cookie in cookies {
            await cookieStore.setCookie(cookie)
        }
    }
}
