import UIKit

/// `haptic` — six named kinds. A page asks for a kind, not a pattern, so the mapping can follow
/// the platform's conventions without a web release.
enum Haptics {
    @MainActor
    static func play(_ kind: String) throws {
        switch kind {
        case "light":
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case "medium":
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        case "heavy":
            UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        case "success":
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        case "warning":
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
        case "error":
            UINotificationFeedbackGenerator().notificationOccurred(.error)
        default:
            throw BridgeError.unsupported
        }
    }
}
