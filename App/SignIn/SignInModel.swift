import Observation
import SwiftUI

/// The sign-in screen's state machine (RFC 0135 §5.1): sign in, choose a password (an invited
/// person's first sign-in), reset a forgotten one, create an account (open sign-up only) and
/// confirm it. The password lives here only for the flow and is dropped when it ends (P2).
@MainActor
@Observable
final class SignInModel {
    enum Step: Equatable {
        case signIn
        case newPassword(challenge: String)
        case forgot
        case reset
        case signUp
        case verify(destination: String)
    }

    var step: Step = .signIn
    var email = ""
    var password = ""
    var newPassword = ""
    var code = ""
    var firstName = ""
    var lastName = ""
    private(set) var busy = false
    private(set) var error: String?
    private(set) var notice: String?
    private(set) var methods: AuthMethods = .fallback
    /// The pool asked for something this screen doesn't do (MFA): only the sheet can go on.
    private(set) var needsAnotherWay = false
    @ObservationIgnored private var signedIn = false

    @ObservationIgnored var onSignedIn: () -> Void = {}
    @ObservationIgnored var onSignInAnotherWay: () async -> Void = {}
    @ObservationIgnored private let client: AuthClient

    init(client: AuthClient) {
        self.client = client
    }

    /// The screen is about to show: start from the top, and learn what it should offer.
    func prepare() {
        clearSecrets()
        step = .signIn
        error = nil
        notice = nil
        busy = false
        signedIn = false
        needsAnotherWay = false
        Task { methods = await client.methods() }
    }

    /// The web app took over: nothing of the flow stays in memory.
    func finish() {
        clearSecrets()
        busy = false
    }

    var offersAnotherWay: Bool { needsAnotherWay || !methods.otherProviders.isEmpty }

    func go(to next: Step) {
        error = nil
        notice = nil
        if next == .signIn || next == .forgot { code = ""; newPassword = "" }
        step = next
    }

    // MARK: - Actions

    func submitSignIn() {
        run {
            let outcome = try await self.client.signIn(email: self.trimmedEmail, password: self.password)
            self.handle(outcome)
        }
    }

    func submitNewPassword(challenge: String) {
        run {
            let outcome = try await self.client.answerNewPassword(
                email: self.trimmedEmail, challenge: challenge, newPassword: self.newPassword
            )
            self.handle(outcome)
        }
    }

    func submitForgot() {
        run {
            try await self.client.forgot(email: self.trimmedEmail)
            self.step = .reset
            self.notice = String(localized: "If there's an account for \(self.trimmedEmail), we've emailed it a code.")
        }
    }

    func submitReset() {
        run {
            try await self.client.reset(email: self.trimmedEmail, code: self.trimmedCode, newPassword: self.newPassword)
            self.password = self.newPassword
            let outcome = try await self.client.signIn(email: self.trimmedEmail, password: self.password)
            self.handle(outcome)
        }
    }

    func submitSignUp() {
        run {
            let destination = try await self.client.signUp(
                email: self.trimmedEmail,
                password: self.password,
                firstName: self.firstName.trimmingCharacters(in: .whitespaces),
                lastName: self.lastName.trimmingCharacters(in: .whitespaces)
            )
            self.step = .verify(destination: destination)
        }
    }

    func submitVerify() {
        run {
            try await self.client.confirm(email: self.trimmedEmail, code: self.trimmedCode)
            let outcome = try await self.client.signIn(email: self.trimmedEmail, password: self.password)
            self.handle(outcome)
        }
    }

    func resendCode() {
        run {
            try await self.client.resend(email: self.trimmedEmail)
            self.notice = String(localized: "We sent a new code.")
        }
    }

    func signInAnotherWay() {
        Task { await onSignInAnotherWay() }
    }

    // MARK: - Plumbing

    private var trimmedEmail: String { email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
    private var trimmedCode: String { code.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func handle(_ outcome: PasswordOutcome) {
        switch outcome {
        case .signedIn:
            try? Haptics.play("success")
            clearSecrets()
            signedIn = true
            onSignedIn()
        case .newPassword(let challenge):
            newPassword = ""
            step = .newPassword(challenge: challenge)
        case .otherChallenge:
            needsAnotherWay = true
            error = String(localized: "This account needs another way to sign in.")
        }
    }

    private func run(_ action: @escaping () async throws -> Void) {
        guard !busy else { return }
        busy = true
        error = nil
        notice = nil
        Task {
            do {
                try await action()
            } catch let failure as AuthFailure {
                self.error = failure.message
                try? Haptics.play("error")
                // An account that never confirmed its email: send the person to the code.
                if failure.code == "not-confirmed", self.step == .signIn {
                    self.step = .verify(destination: self.trimmedEmail)
                }
            } catch {
                self.error = AuthFailure.unknown.message
                try? Haptics.play("error")
            }
            // A sign-in stays busy until the web app reports `ready`; everything else is done.
            if !self.signedIn { self.busy = false }
        }
    }

    private func clearSecrets() {
        password = ""
        newPassword = ""
        code = ""
    }
}
