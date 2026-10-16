import SwiftUI

/// The app is a frame around the project's web app (RFC 0094). Everything product-shaped lives
/// on the web side; this target only adds what a phone can do and a page cannot.
@main
struct ShellApp: App {
    @State private var model = ShellModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ShellView(model: model)
                // Universal links to the web host and `<URL_SCHEME>://` links both land here.
                .onOpenURL { url in model.open(url) }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.appStateChanged(active: true) }
            if phase == .background { model.appStateChanged(active: false) }
        }
    }
}
