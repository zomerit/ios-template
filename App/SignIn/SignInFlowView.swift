import SwiftUI

/// The native sign-in screen (RFC 0135 §5.1), drawn from the app's own assets: its icon, name,
/// launch colour and accent. One step at a time; the model decides which.
struct SignInFlowView: View {
    @Bindable var model: SignInModel

    var body: some View {
        ZStack {
            Color("LaunchBackground").ignoresSafeArea()
            ScrollView {
                VStack(spacing: 28) {
                    header
                    VStack(spacing: 16) {
                        step
                        if let notice = model.notice {
                            Text(notice)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        if let error = model.error {
                            Text(error)
                                .font(.footnote.weight(.medium))
                                .foregroundStyle(.red)
                                .multilineTextAlignment(.center)
                                .accessibilityAddTraits(.isStaticText)
                        }
                    }
                    .padding(20)
                    .background(.background, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .shadow(color: .black.opacity(0.08), radius: 16, y: 4)
                }
                .frame(maxWidth: 440)
                .padding(.horizontal, 20)
                .padding(.vertical, 48)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .animation(.easeOut(duration: 0.2), value: model.step)
        .tint(Color.accentColor)
    }

    private var header: some View {
        VStack(spacing: 12) {
            Image("LaunchIcon")
                .resizable()
                .scaledToFit()
                .frame(width: 72, height: 72)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .accessibilityHidden(true)
            Text(AppConfig.displayName)
                .font(.title2.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
        }
    }

    @ViewBuilder private var step: some View {
        switch model.step {
        case .signIn: SignInFormView(model: model)
        case .newPassword(let challenge): NewPasswordView(model: model, challenge: challenge)
        case .forgot, .reset: ResetView(model: model)
        case .signUp: SignUpView(model: model)
        case .verify(let destination): VerifyCodeView(model: model, destination: destination)
        }
    }
}

/// The primary button every step ends with: full width, a spinner while busy.
struct SignInButton: View {
    let title: LocalizedStringKey
    let busy: Bool
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Text(title).opacity(busy ? 0 : 1)
                if busy { ProgressView() }
            }
            .frame(maxWidth: .infinity, minHeight: 28)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(busy || !enabled)
    }
}

/// A text field styled for the sign-in card, with its label read by VoiceOver.
struct SignInField: View {
    let label: LocalizedStringKey
    @Binding var text: String
    var content: UITextContentType?
    var keyboard: UIKeyboardType = .default
    var secure = false

    var body: some View {
        Group {
            if secure {
                SecureField(label, text: $text)
            } else {
                TextField(label, text: $text)
                    .keyboardType(keyboard)
            }
        }
        .textContentType(content)
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .padding(.horizontal, 14)
        .frame(minHeight: 48)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
