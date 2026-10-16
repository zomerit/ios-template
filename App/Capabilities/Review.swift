import StoreKit
import UIKit

/// `requestReview` — the App Store rating prompt (RFC 0135 §6.1). iOS decides whether it shows
/// (at most three times a year, never in TestFlight); asking costs nothing when it doesn't.
@MainActor
enum Review {
    static func request() {
        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive })
        else { return }
        AppStore.requestReview(in: scene)
    }
}
