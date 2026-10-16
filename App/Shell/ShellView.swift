import SwiftUI

/// The web view, always mounted (its script handlers are registered once), with the launch,
/// sign-in and offline screens layered on top while they apply.
struct ShellView: View {
    let model: ShellModel

    var body: some View {
        ZStack {
            WebView(model: model)
                .ignoresSafeArea() // the page owns the safe areas via viewport-fit=cover + env()

            switch model.phase {
            case .launching:
                LaunchView()
            case .signIn:
                SignInFlowView(model: model.signIn)
                    .transition(.opacity)
            case .offline(let message):
                OfflineView(message: message) { model.reload() }
            case .web:
                EmptyView()
            }
        }
        .animation(.easeOut(duration: 0.2), value: model.phase)
    }
}

/// Mirrors the system launch screen (`UILaunchScreen` in Info.plist) so the hand-over to the
/// first paint is seamless.
private struct LaunchView: View {
    var body: some View {
        ZStack {
            Color("LaunchBackground").ignoresSafeArea()
            Image("LaunchIcon")
                .resizable()
                .scaledToFit()
                .frame(width: 96, height: 96)
        }
    }
}
