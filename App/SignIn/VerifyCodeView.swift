import SwiftUI

/// The code Cognito emailed to confirm a new account. Confirming signs the person in with the
/// password they just chose.
struct VerifyCodeView: View {
    @Bindable var model: SignInModel
    let destination: String

    var body: some View {
        VStack(spacing: 12) {
            Text("Check your email")
                .font(.headline)
            Text("We sent a code to \(destination).")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            SignInField(label: "Code", text: $model.code, content: .oneTimeCode, keyboard: .numberPad)
                .submitLabel(.go)
                .onSubmit(submit)
            if model.password.isEmpty {
                // Reached from a sign-in of an unconfirmed account: the password is needed again.
                SignInField(label: "Password", text: $model.password, content: .password, secure: true)
            }
            SignInButton(title: "Confirm", busy: model.busy, enabled: valid, action: submit)
            Button("Send a new code", action: model.resendCode)
                .font(.footnote)
                .frame(minHeight: 44)
            Button("Back to sign in") { model.go(to: .signIn) }
                .font(.footnote)
                .frame(minHeight: 44)
        }
    }

    private var valid: Bool { !model.code.isEmpty && !model.password.isEmpty }

    private func submit() {
        guard valid else { return }
        model.submitVerify()
    }
}
