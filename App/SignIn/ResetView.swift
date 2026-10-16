import SwiftUI

/// Forgot password: the email, then the emailed code (iOS fills it from Mail) and a new password.
/// A Google-only account gets a password this way too (RFC 0130).
struct ResetView: View {
    @Bindable var model: SignInModel

    var body: some View {
        VStack(spacing: 12) {
            Text("Reset your password")
                .font(.headline)
            if model.step == .forgot {
                SignInField(label: "Email", text: $model.email, content: .username, keyboard: .emailAddress)
                    .submitLabel(.send)
                    .onSubmit(model.submitForgot)
                SignInButton(title: "Send code", busy: model.busy, enabled: model.email.contains("@"), action: model.submitForgot)
            } else {
                SignInField(label: "Code", text: $model.code, content: .oneTimeCode, keyboard: .numberPad)
                SignInField(label: "New password", text: $model.newPassword, content: .newPassword, secure: true)
                PasswordRules(policy: model.methods.passwordPolicy, password: model.newPassword)
                SignInButton(title: "Set password and sign in", busy: model.busy, enabled: valid, action: model.submitReset)
                Button("Send the code again", action: model.submitForgot)
                    .font(.footnote)
                    .frame(minHeight: 44)
            }
            Button("Back to sign in") { model.go(to: .signIn) }
                .font(.footnote)
                .frame(minHeight: 44)
        }
    }

    private var valid: Bool {
        !model.code.isEmpty && PasswordRules.satisfied(model.newPassword, model.methods.passwordPolicy)
    }
}
