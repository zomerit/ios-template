import SwiftUI

/// Choose a password — an invited person's first sign-in, with the temporary password Cognito
/// emailed them (RFC 0121, RFC 0124). iOS suggests a strong password for `.newPassword`.
struct NewPasswordView: View {
    @Bindable var model: SignInModel
    let challenge: String

    var body: some View {
        VStack(spacing: 12) {
            Text("Choose a password")
                .font(.headline)
            Text("This is your first sign-in. Pick the password you'll use from now on.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            SignInField(label: "New password", text: $model.newPassword, content: .newPassword, secure: true)
                .submitLabel(.go)
                .onSubmit(submit)
            PasswordRules(policy: model.methods.passwordPolicy, password: model.newPassword)
            SignInButton(title: "Continue", busy: model.busy, enabled: valid, action: submit)
            Button("Back to sign in") { model.go(to: .signIn) }
                .font(.footnote)
                .frame(minHeight: 44)
        }
    }

    private var valid: Bool { PasswordRules.satisfied(model.newPassword, model.methods.passwordPolicy) }

    private func submit() {
        guard valid else { return }
        model.submitNewPassword(challenge: challenge)
    }
}
