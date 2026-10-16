import SwiftUI

/// Email and password. Password AutoFill offers the person's saved sign-ins for the web host
/// (`webcredentials`), and iOS offers to save the password once it worked.
struct SignInFormView: View {
    @Bindable var model: SignInModel
    @FocusState private var focus: Field?

    private enum Field { case email, password }

    var body: some View {
        VStack(spacing: 12) {
            SignInField(label: "Email", text: $model.email, content: .username, keyboard: .emailAddress)
                .focused($focus, equals: .email)
                .submitLabel(.next)
                .onSubmit { focus = .password }
            SignInField(label: "Password", text: $model.password, content: .password, secure: true)
                .focused($focus, equals: .password)
                .submitLabel(.go)
                .onSubmit(submit)

            SignInButton(title: "Sign in", busy: model.busy, enabled: canSubmit, action: submit)
                .padding(.top, 4)

            HStack {
                Button("Forgot password?") { model.go(to: .forgot) }
                Spacer()
                if model.methods.signUpIsOpen {
                    Button("Create account") { model.go(to: .signUp) }
                }
            }
            .font(.footnote)
            .frame(minHeight: 44)

            if model.offersAnotherWay {
                Button("Sign in another way", action: model.signInAnotherWay)
                    .font(.footnote)
                    .frame(minHeight: 44)
            }
        }
    }

    private var canSubmit: Bool { model.email.contains("@") && !model.password.isEmpty }

    private func submit() {
        guard canSubmit else { return }
        focus = nil
        model.submitSignIn()
    }
}
