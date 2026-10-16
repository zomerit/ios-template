import SwiftUI

/// Create an account — offered only when the app's sign-up is open (RFC 0121, RFC 0135 §5.7).
struct SignUpView: View {
    @Bindable var model: SignInModel

    var body: some View {
        VStack(spacing: 12) {
            Text("Create your account")
                .font(.headline)
            HStack(spacing: 8) {
                SignInField(label: "First name", text: $model.firstName, content: .givenName)
                SignInField(label: "Last name", text: $model.lastName, content: .familyName)
            }
            SignInField(label: "Email", text: $model.email, content: .username, keyboard: .emailAddress)
            SignInField(label: "Password", text: $model.password, content: .newPassword, secure: true)
            PasswordRules(policy: model.methods.passwordPolicy, password: model.password)
            SignInButton(title: "Create account", busy: model.busy, enabled: valid, action: model.submitSignUp)
            Button("I already have an account") { model.go(to: .signIn) }
                .font(.footnote)
                .frame(minHeight: 44)
        }
    }

    private var valid: Bool {
        model.email.contains("@") && PasswordRules.satisfied(model.password, model.methods.passwordPolicy)
    }
}
