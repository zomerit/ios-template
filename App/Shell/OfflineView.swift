import SwiftUI

/// Shown instead of a WebKit error page when the first load cannot happen. Plain words, one
/// action. Connectivity returning reloads on its own; the button is for everything else.
struct OfflineView: View {
    let message: String
    let retry: () -> Void

    var body: some View {
        ZStack {
            Color("LaunchBackground").ignoresSafeArea()
            VStack(spacing: 16) {
                Image("LaunchIcon")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 72, height: 72)
                Text("Can't reach \(AppConfig.displayName)")
                    .font(.title3.weight(.semibold))
                Text(message)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button("Try again", action: retry)
                    .buttonStyle(.borderedProminent)
                    .padding(.top, 8)
            }
            .padding(32)
        }
    }
}
